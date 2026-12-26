;; squad-rules.fnl -- What the page of a squad still asks the original.
;;
;; The rules behind these answers belong to the simulation, and get here when that does. Teams and
;; players are numbered from 1 here, and from 0 in the original.

(local fraction-call (require :host.fraction-call))
(local layout (require :host.layout))
(local memory (require :host.memory))

(local find-match 0x40FDC)
(local find-competitions 0x33B48)
(local on-country-duty 0x67D98)
(local cup-check 0x67B28)
(local cup-bars [:cup-tied :just-moved])
(local suspension-check 0x67A68)
(local suspended 2)
(local foreign-check 0x67C60)
(local list-bids 0x86B14)
(local list-suitors 0x7FEFC)
(local unhappy-check 0x8143C)
(local estimate-value 0x8B8D8)
(local on-national-day 1)         ; the kind of match that a country's team has
(local soon 2)                    ; days
(local anything -1)
(local scratch layout.text)
(local scratch-size 64)

(local day-numbers (+ layout.slide 0x1F3AA0))
(local day-size 0x1A)
(local matches (+ layout.slide 0x97F6A4))
(local matches-size 0x695)        ; of one day
(local match-size 14)

(fn yes? [answer]
  "Has a routine that returns one byte returned anything but 0?"
  (not= 0 (bit.band answer 0xFF)))

(fn as-byte [answer]
  "The signed byte that a routine has returned."
  (bit.arshift (bit.lshift answer 24) 24))

(fn as-short [answer]
  "The signed 16-bit number that a routine has returned."
  (bit.arshift (bit.lshift answer 16) 16))

(fn read-match [guest {: day : month} index]
  "The match with a number among those of a day: its competition and the round there, both teams,
and its report."
  (let [day-number (memory.read-i16 guest (+ day-numbers (* day day-size) (* 2 month)))
        at (+ matches (* day-number matches-size) (* index match-size))
        team (fn [offset] (+ 1 (bit.band 0xFFF (memory.read-u16 guest (+ at offset)))))
        low (fn [byte] (bit.arshift (bit.lshift byte 25) 25))       ; without the highest bit
        report (bit.arshift (bit.lshift (memory.read-u16 guest (+ at 11)) 18) 18)]
    {:competition (+ 1 (low (. guest.bytes at)))
     :round (low (. guest.bytes (+ at 1)))
     :home (team 2)
     :away (team 4)
     :report (when (not= 0 report) report)}))

(fn search-match [machine team date {: kind : direction : in-days?}]
  "Look for a match of a team from a date on, or before it. Returns what the original does, and the
date that it has found."
  (let [{:memory guest} machine
        bytes guest.bytes
        [day month year] [scratch (+ scratch 1) (+ scratch 2)]]
    (set (. bytes day) date.day)
    (set (. bytes month) date.month)
    (set (. bytes year) date.year)
    (let [found (machine:call find-match {:eax day :edx month :ebx year :ecx (- team 1)}
                              anything anything (or kind anything) anything anything
                              direction (if in-days? 1 0))]
      (values (as-short found)
              {:day (. bytes day) :month (. bytes month) :year (. bytes year)}))))

(fn find-next-match [machine team today]
  "The next match of a team, or nil."
  (let [(index date) (search-match machine team today {:direction 1})]
    (when (<= 0 index) (read-match machine.memory date index))))

(fn find-earlier-match [machine team date]
  "The last match of a team up to a date, or nil."
  (let [(index found) (search-match machine team date {:direction -1})]
    (when (<= 0 index) (values (read-match machine.memory found index) found))))

(fn list-competitions [machine team with-table?]
  "The numbers of the competitions that a team is in, the most important one first."
  (let [count (machine:call find-competitions {:eax (- team 1) :edx scratch
                                               :ebx (if with-table? 1 0)})]
    (fcollect [i 0 (- (as-byte count) 1)] (+ 1 (. machine.memory.bytes (+ scratch i))))))

(fn has-text? [machine address]
  "Is there a text at the address that a routine has returned?"
  (not= 0 (. machine.memory.bytes (% address 0x100000000))))

(fn make-rules [machine today]
  "The questions of `sim/availability.fnl` and of the page itself, as functions."
  (let [question (fn [listing player ?team ?competition]
                   (machine:call listing {:eax (- player 1) :edx (- (or ?team 1) 1)
                                          :ebx (- (or ?competition 1) 1)}))]
    {:away-with-country? (fn [player] (yes? (question on-country-duty player)))
     :country-plays-soon? (fn [team]
                            (let [days (search-match machine team today
                                                     {:kind on-national-day :direction 1
                                                      :in-days? true})]
                              (<= 0 days soon)))
     :get-cup-bar (fn [player team competition]
                    (. cup-bars (as-byte (question cup-check player team competition))))
     :suspended? (fn [player competition]
                   (= suspended (as-byte (question suspension-check player competition))))
     :foreign? (fn [player team] (yes? (question foreign-check player team)))
     :has-bid? (fn [player] (has-text? machine (question list-bids player)))
     :wanted? (fn [player] (has-text? machine (question list-suitors player)))
     :unhappy? (fn [player] (< 0 (as-byte (question unhappy-check player))))
     :estimate-value (fn [player]
                       (fraction-call.call machine estimate-value
                                           {:eax (- player 1) :edx 1 :ebx anything}))
     :find-next-match (fn [team] (find-next-match machine team today))
     :find-earlier-match (fn [team date] (find-earlier-match machine team date))
     :list-competitions (fn [team with-table?] (list-competitions machine team with-table?))}))

{: make-rules}
