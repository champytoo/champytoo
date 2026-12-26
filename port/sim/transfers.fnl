;; transfers.fnl -- Which transfers a list has, and in which order.
;;
;; The game keeps those of the last twelve months: when a month begins, the ones of a year ago go.

(local calendar (require :sim.calendar))
(local teams (require :sim.teams))

(local month-count 12)
(local best-club 200)
;; Among transfers with the same fee, the higher of these comes first.
(local ranks {:loan 3 :free 4 :player-manager 6})

;; The kinds of lists, by the countries whose clubs or players they are about.
(local countries-of {:british [:england :scotland] :italian [:italy] :german [:germany]
                     :french [:france] :spanish [:spain] :dutch [:netherlands]
                     :belgian [:belgium] :portuguese [:portugal]})

(fn played? [game kind]
  "Is a league of these countries played?"
  (accumulate [found? false _ name (ipairs (. countries-of kind))]
    (or found? (. game.countries name :played?))))

(fn nation-of? [game kind ?nation]
  "Is it a national team of these countries? A club that is no real one has no country."
  (accumulate [found? false _ name (ipairs (. countries-of kind))]
    (accumulate [found? found? _ number (ipairs (. game.countries name :nations))]
      (or found? (= number ?nation)))))

(fn played-nation? [game ?nation]
  "Is it a country with a league that is played?"
  (and (= :number (type ?nation)) (teams.played? game ?nation)))

(fn about? [game {: from : to : player} kind]
  "Does a transfer belong in the list of this kind? What counts is where both clubs and the player
are from. `:other` are those that have nothing to do with a league that is played."
  (let [one-of-them? (fn [fits?]
               (or (fits? (. game.clubs from :nation)) (fits? (. game.clubs to :nation))
                   (fits? (. game.players player :nation))))]
    (if (= kind :released) (= true (. game.ways-out to))
        (. game.ways-out to) false
        (= kind :other) (not (one-of-them? (fn [nation] (played-nation? game nation))))
        (one-of-them? (fn [nation] (nation-of? game kind nation))))))

(fn within-club? [game {: from : to}]
  "Did the player only move between a club and its reserves?"
  (or (= from (. game.clubs to :reserves)) (= to (. game.clubs from :reserves))))

(fn sort-by-swapping [list first?]
  "Sort as the original does it, which decides the order of equal ones. `first?` tells whether one
has to be before another."
  (for [i 1 (- (length list) 1)]
    (for [j (+ i 1) (length list)]
      (when (first? (. list j) (. list i))
        (set ((. list i) (. list j)) (values (. list j) (. list i))))))
  list)

(fn dearer? [one other]
  "Did one cost more? Among those without a fee, loans come last."
  (or (< other.fee one.fee)
      (and (= other.fee one.fee)
           (< (or (. ranks other.kind) other.kind) (or (. ranks one.kind) one.kind)))))

(fn measure-club [{: reputation : extra-reputation : squad-quality}]
  "How good a club is, from 1 to 200."
  (math.max 1 (math.min best-club (+ (math.floor (/ squad-quality 2))
                                     (* 5 (+ reputation extra-reputation))))))

(fn list-month [game transfers kind month]
  "The transfers of one kind in a month, the dearest first."
  (let [found (icollect [_ transfer (ipairs transfers)]
                (when (and (= month transfer.date.month) (about? game transfer kind)
                           (not (within-club? game transfer)))
                  transfer))
        measure (fn [transfer] (measure-club (. game.clubs transfer.from)))]
    (sort-by-swapping found (case kind
                              :other (fn [one other]
                                       (or (< other.fee one.fee)
                                           (and (= other.fee one.fee)
                                                (< (measure other) (measure one)))))
                              :released (fn [one other] (< other.fee one.fee))
                              _ dearer?))))

(fn list-latest [game transfers]
  "The transfers since the player last went on, the dearest first; if there are none, the last."
  (let [public (fn [transfer] (when (not (within-club? game transfer)) transfer))
        since (or game.last-turn {:day 0 :month 0 :year 0})
        found (icollect [_ transfer (ipairs transfers)]
                (when (not (calendar.later? since transfer.date)) (public transfer)))]
    (when (and (= 0 (length found)) (< 0 (length transfers)))
      (table.insert found (public (. transfers (length transfers)))))
    (sort-by-swapping found dearer?)))

(fn list-team [transfers team direction]
  "Those who came to a team, for `:in`, or who left it, for `:out`; the latest first."
  (let [side (if (= direction :in) :to :from)]
    (sort-by-swapping (icollect [_ transfer (ipairs transfers)]
                        (when (= team (. transfer side)) transfer))
                      (fn [one other] (calendar.later? one.date other.date)))))

(fn turn-month [today {: month : year} step keep-bug?]
  "The month before or after another; `step` is -1 or 1. After this month comes the next one of last
year. The original still gave it this year, and counted on from there."
  (let [new (+ 1 (% (+ month step -1) month-count))
        year (if (not keep-bug?) (if (<= new today.month) today.year (- today.year 1))
                 (= new (if (< step 0) today.month (+ today.month 1))) today.year
                 (= new (if (< step 0) month-count 1)) (+ year step)
                 year)]
    {:month new : year}))

{: played? : list-month : list-latest : list-team : turn-month}
