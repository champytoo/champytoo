;; transfers.fnl -- The port's pages of transfers against the original's.
;;
;;     luajit port/test/run.lua transfers               in the first weeks
;;     luajit port/test/run.lua transfers season/1998-03     in a month of the recorded season

(local driver (require :test.driver))
(local layout (require :host.layout))
(local memory (require :host.memory))
(local pages (require :test.pages))
(local rules (require :sim.transfers))

(local show-menu 0x12194)
(local show-months 0x8EA00)
(local show-latest 0x8F570)
(local show-team 0x8FC54)
(local done 99)
(local first-list 3)
(local last-list 12)
(local month-count 12)
(local first-player 10)
(local arsenal 592)                                 ; counted from 0
(local team-step 211)
(local first-team 5)                                ; those before are no real teams
(local club-count (+ layout.slide 0xA3AF6A))
(local extra-reputations (+ layout.slide 0x58529E)) ; one byte in each club
(local club-size 0x5BA)
(local nobody-leaves (+ layout.slide 0xA44965))   ; or pages without a manager close by themselves
(local countries (+ layout.slide 0xA448FB))         ; whether each is played, one byte each
(local most-lists 4)             ; the first countries; two of them share a list
(local transfers (+ layout.slide 0xF9850))
(local transfer-size 0x15)
(local transfer-count (+ layout.slide 0xA3AF26))

(fn vary [bytes at i]
  "Give a transfer another fee, kind or date than it had, so that every sort is there."
  (set (. bytes (+ at 0xA)) (% i 7))
  (set (. bytes (+ at 0x13)) (if (= 0 (% i 5)) 1 0))
  (set (. bytes (+ at 0x14)) (if (= 0 (% i 3)) 1 0))
  (set (. bytes (+ at 1)) (+ 1 (% (* 7 i) 28))))

(fn make-pair [state ?vary-all?]
  "Both machines, with pages that wait for the player, and if wanted with other transfers."
  (let [pair (pages.make-pair state (fn [bytes] (set (. bytes nobody-leaves) 1)))]
    (when ?vary-all?
      (each [_ {:memory guest} (ipairs pair)]
        (for [i 0 (- (memory.read-i16 guest transfer-count) 1)]
          (vary guest.bytes (+ transfers (* i transfer-size)) i))
        (for [i 0 (- (memory.read-i16 guest club-count) 1)]
          (set (. guest.bytes (+ extra-reputations (* i club-size))) (% i 3)))))
    pair))

(fn open-page [pair address argument where]
  "Show a page in both."
  (pages.compare-endings pair (pages.begin pair address {:eax argument}) where))

(fn turn-pages [pair previous next where]
  "To the last page of a list and one step further, and back. The original can go on from an empty
page to more empty ones."
  (when (driver.has-control? (. pair 1) first-player)
    (for [i 1 3] (pages.press pair next (.. where ", next " i)))
    (for [i 1 3] (pages.press pair previous (.. where ", previous " i)))))

(fn check-menu [state]
  "The menu, each list from there, a player's page, and the buttons that need a manager."
  (let [pair (make-pair state)]
    (open-page pair show-menu 0 state)
    (for [number 0 last-list]
      (when (driver.has-control? (. pair 1) number)
        (let [where (.. state ", button " number)]
          (pages.press pair number where)
          (when (and (< first-list number) (driver.has-control? (. pair 1) first-player))
            (pages.press pair first-player (.. where ", player"))
            (pages.press pair done (.. where ", player, done")))
          (pages.press pair done (.. where ", done")))))
    (assert (pages.press pair done state) "the menu stays")
    (pages.compare-everything pair)))

(fn play-most [pair]
  "Pretend that as many countries have a league as a game can have, for the largest menu."
  (each [_ {:memory guest} (ipairs pair)]
    (for [i 0 (- most-lists 1)] (set (. guest.bytes (+ countries i)) 1))))

(fn check-largest-menu [state]
  "The menu with as many lists as there can be."
  (let [pair (make-pair state)]
    (play-most pair)
    (open-page pair show-menu 0 (.. state ", most lists"))
    (pages.close pair)))

(fn check-months [state vary?]
  "Every list in every month, there and back."
  (let [pair (make-pair state vary?)]
    (for [list first-list last-list]
      (let [where (.. state ", list " list)]
        (open-page pair show-months list where)
        (turn-pages pair 2 3 where)
        (for [i 1 (+ month-count 1)] (pages.press pair 0 (.. where ", month before " i)))
        (for [i 1 (+ month-count 2)] (pages.press pair 1 (.. where ", month after " i)))
        (pages.press pair done where)))
    (pages.compare-everything pair)))

(fn check-latest [state vary?]
  "The latest transfers."
  (let [pair (make-pair state vary?)]
    (open-page pair show-latest 0 (.. state ", latest"))
    (turn-pages pair 0 1 (.. state ", latest"))
    (pages.press pair done state)
    (pages.compare-everything pair)))

(fn check-teams [state vary?]
  "Who came to and left Arsenal and teams from everywhere."
  (let [pair (make-pair state vary?)
        check (fn [team]
                (let [where (.. state ", team " team)]
                  (open-page pair show-team team where)
                  (turn-pages pair 1 2 where)
                  (pages.press pair 0 (.. where ", out"))
                  (turn-pages pair 1 2 (.. where ", out"))
                  (pages.press pair 0 (.. where ", in"))
                  (pages.press pair done where)))]
    (check arsenal)
    (for [team first-team (- (memory.read-i16 (. pair 1 :memory) club-count) 1) team-step]
      (check team))
    (pages.compare-everything pair)))

(fn check-years []
  "The year of each month, which the original has wrong for those after this one."
  (let [today {:month 3 :year 98}
        turn (fn [steps step]
               (faccumulate [shown today _ 1 steps] (rules.turn-month today shown step)))]
    (each [_ [steps step month year] (ipairs [[1 1 4 97] [9 1 12 97] [10 1 1 98] [12 1 3 98]
                                              [2 -1 1 98] [3 -1 12 97] [11 -1 4 97]])]
      (let [shown (turn steps step)]
        (assert (and (= shown.month month) (= shown.year year))
                (.. steps " months: " shown.month "." shown.year))))))

(fn run [?state]
  "Go through the pages in one state of the game, or in two."
  (check-years)
  (each [_ state (ipairs (if ?state [?state] [:match-day]))]
    (check-menu state)
    (check-largest-menu state)
    (each [_ vary? (ipairs [false true])]
      (check-months state vary?)
      (check-latest state vary?)
      (check-teams state vary?))))

{: run}
