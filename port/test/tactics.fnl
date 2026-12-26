;; tactics.fnl -- The port's page of a team's tactics against the original's.
;;
;;     luajit port/test/run.lua tactics                     Arsenal before and during a match
;;     luajit port/test/run.lua tactics teams main 20       every 20th team

(local driver (require :test.driver))
(local layout (require :host.layout))
(local memory (require :host.memory))
(local pages (require :test.pages))
(local controls (. (require :ui.tactics) :controls))

(local show-tactics 0x6CBDC)
(local arsenal 592)                                 ; counted from 0
(local first-team 5)                                ; those before are no real teams
(local usual-step 97)
(local club-count (+ layout.slide 0xA3AF6A))
(local clubs (+ layout.slide 0x585260))
(local club-size 0x5BA)
(local squad-at 0xDA)
(local shirts-at 0x125)
(local captain-at 0x167)
(local captain-chosen-at 0x168)
(local shirt-count 16)
(local nobody-leaves (+ layout.slide 0xA44965))     ; or pages without a manager close by themselves
(local entries (+ layout.slide 0xA42B5D))           ; what each shirt of the home side did
(local entry-size 0x33)
(local side-size 0x330)
(local best-shirt (+ layout.slide 0xA43264))
(local best-team (+ layout.slide 0xA43269))
(local formation-count 19)
(local style-count 3)
(local right-button 2)
(local left-half 40)                                ; so far from the middle of a button
(local [name place on-pitch] [controls.name controls.place controls.on-pitch])

;; What to drag where, and with which button if not the left one.
(local moves [[(+ on-pitch 2) (+ place 20)] [on-pitch (+ place 13)]
              [(+ on-pitch 3) (+ place 30)] [(+ on-pitch 9) place]
              [(+ on-pitch 4) (+ place 18) right-button] [(+ on-pitch 5) (+ place 7) right-button]
              [(+ on-pitch 6) place right-button] [(+ on-pitch 7) (+ place 28)]
              [(+ on-pitch 8) (+ place 8)] [(+ on-pitch 10) (+ place 9)]
              [(+ on-pitch 2) controls.done] [(+ on-pitch 1) (+ place 21) right-button]
              [(+ on-pitch 1) (+ place 26)] [(+ on-pitch 1) (+ place 1)]])
(local marks [[controls.captain (+ controls.captain 4)] [(+ controls.captain 4) (+ name 6)]
              [(+ controls.captain 6) (+ name 13)] [(+ controls.captain 6) controls.done]
              [(+ controls.penalties 8) (+ controls.penalties 1)]
              [(+ controls.penalties 1) (+ name 2)] [(+ controls.corners 10) (+ name 8)]
              [(+ controls.corners 8) (+ controls.corners 9)]
              [(+ controls.free-kicks 7) (+ name 10)]])
(local shootout-marks [[(+ controls.penalties 8) (+ controls.penalties 2)]
                       [(+ controls.penalties 2) (+ name 9)]
                       [(+ controls.penalties 3) (+ controls.penalties 10)]])
(local exchanges [[1 2] [12 13] [3 12] [13 4] [5 controls.done] [3 14] [15 6] [14 7]])
;; What some shirts did in the match, as the bytes of an entry from its status on.
(local deeds {1 [5 0 0 0 0 0] 2 [3 0 17 0 1 1] 5 [4 0 21 0 0 0] 8 [5 0 0 0 1 0] 9 [3 0 25 0 2 1]
              10 [5 0 0 0 1 0]})
(local [status-at rating-at goals-at] [0x8 0x24 0x30])

(fn find-club [team]
  "Where a team is in memory."
  (+ clubs (* team club-size)))

(fn dress [guest team]
  "Give the first players of the squad the shirts, but nobody shirt 15, and name the captain."
  (for [i 0 (- shirt-count 1)]
    (memory.write-u16 guest (+ (find-club team) shirts-at (* 4 i))
                      (if (= i 14) 0xFFFF
                          (memory.read-u16 guest (+ (find-club team) squad-at (* 2 i))))))
  (set (. guest.bytes (+ (find-club team) captain-at)) 1)
  (set (. guest.bytes (+ (find-club team) captain-chosen-at)) 0))

(fn make-pair [state ?change]
  "Both machines, with pages that wait for the player."
  (let [pair (pages.make-pair state (fn [bytes] (set (. bytes nobody-leaves) 1)))]
    (each [_ {:memory guest} (ipairs pair)] (when ?change (?change guest)))
    pair))

(fn open-page [pair {: team : side : shootout} where]
  "Show the page of a team, numbered from 0, in both."
  (pages.compare-endings pair (pages.begin pair show-tactics
                                           {:eax team :edx (or side 0) :ebx (or shootout 0)})
                         where))

(fn press-left [game number]
  "Click on the left half of a button."
  (let [(x y) (driver.find-middle game number)] (driver.click game (- x left-half) y)))

(fn check-buttons [pair where]
  "Every formation and style, there and back."
  (each [_ [number count] (ipairs [[controls.formation formation-count]
                                   [controls.style style-count]])]
    (for [i 1 (+ count 1)] (pages.press pair number (.. where ", button " number ", " i)))
    (for [i 1 (+ count 1)]
      (pages.compare-endings pair (pages.act pair (fn [game] (press-left game number)))
                             (.. where ", button " number " back " i)))))

(fn drag-all [pair list where]
  "Drag one control after the other, and leave the messages that this may lead to."
  (each [_ [from to ?button] (ipairs list)]
    (let [where (.. where ", from " from " to " to)]
      (pages.compare-endings pair (pages.act pair (fn [game] (driver.drag game from to ?button)))
                             where)
      (when (not (driver.has-control? (. pair 1) controls.formation))
        (pages.press pair controls.done (.. where ", message"))))))

(fn leave [pair where ?answer]
  "Leave the page, if asked with an answer, and compare all memory."
  (let [left? (pages.press pair controls.done (.. where ", done"))]
    (assert (= left? (= nil ?answer)) (.. where ": a wrong question"))
    (when ?answer
      (assert (pages.press pair ?answer (.. where ", answer")) (.. where ": no way out"))))
  (pages.compare-everything pair))

(fn check-page [state shootout list]
  "Everything on the page before a match."
  (let [pair (make-pair state (fn [guest] (dress guest arsenal)))
        where (.. state (if (= shootout 0) "" " before a shootout"))]
    (open-page pair {:team arsenal : shootout} where)
    (drag-all pair list where)
    (when (= shootout 0)
      (drag-all pair moves where)
      (each [_ number (ipairs [controls.undo controls.rules controls.done name controls.done])]
        (pages.press pair number (.. where ", button " number)))
      (check-buttons pair where)
      (drag-all pair [(. list 1)] where))
    (leave pair where)))

(fn mark-deeds [guest side]
  "Let some players have been shown cards, scored, or be hurt, and one be the best."
  (set (. guest.bytes best-shirt) 8)
  (memory.write-u16 guest best-team arsenal)
  (each [shirt deed (pairs deeds)]
    (let [at (+ entries (* side side-size) (* (- shirt 1) entry-size))]
      (each [i value (ipairs deed)] (set (. guest.bytes (+ at status-at i -1)) value))
      (set (. guest.bytes (+ at rating-at)) (% shirt 10))
      (set (. guest.bytes (+ at goals-at)) (% shirt 3)))))

(fn find-side [guest]
  "The side of Arsenal in the match: 0 at home, 1 away."
  (if (= arsenal (memory.read-u16 guest (+ layout.slide 0xA42B1E))) 0 1))

(fn check-match [answer]
  "Bring players on during a match, and answer the question at the end."
  (let [pair (make-pair :in-match)
        side (find-side (. pair 1 :memory))
        where "in a match"]
    (each [_ {:memory guest} (ipairs pair)] (mark-deeds guest side))
    (open-page pair {:team arsenal : side} where)
    (drag-all pair (icollect [_ [from to] (ipairs exchanges)] [from to]) where)
    (each [_ number (ipairs [controls.formation controls.undo])]
      (pages.press pair number (.. where ", button " number)))
    (drag-all pair [[12 0] [3 11]] where)      ; the keeper too, so that someone else gets his place
    (pages.press pair controls.formation where)
    (drag-all pair [[(+ on-pitch 2) (+ place 13)] [(+ on-pitch 6) (+ place 30) right-button]] where)
    (leave pair where answer)))

(fn check-teams [state step]
  "Every so many teams from everywhere, some of them with shirts."
  (let [pair (make-pair state)
        count (memory.read-i16 (. pair 1 :memory) club-count)]
    (for [team first-team (- count 1) step]
      (let [where (.. state ", team " team)]
        (each [_ {:memory guest} (ipairs pair)] (when (= 0 (% team 2)) (dress guest team)))
        (open-page pair {: team} where)
        (pages.press pair controls.done where)))
    (pages.compare-everything pair)))

(fn run [?part ?state ?step]
  "Go through a part of it."
  (if (= ?part :teams) (check-teams (or ?state :main) (or (tonumber ?step) usual-step))
      (= ?part :match) (do (check-match 0) (check-match 1))
      (do (check-page :main 0 marks)
          (check-page :match-day 1 shootout-marks))))

{: run}
