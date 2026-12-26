;; search.fnl -- The port's search for players, and the shortlist, against the original's.
;;
;;     luajit port/test/run.lua search                         in the first weeks
;;     luajit port/test/run.lua search finds season/1998-03    one part in a recorded month

(local calendar (require :sim.calendar))
(local driver (require :test.driver))
(local layout (require :host.layout))
(local live-game (require :host.live-game))
(local memory (require :host.memory))
(local pages (require :test.pages))
(local rules (require :sim.search))
(local states (require :test.states))

(local search 0x903C0)
(local controls {:reset 0 :search 1 :skills 2 :remove 3 :appoint 4 :player 10 :club 30
                 :previous 50 :next 51 :choice 70 :done 99})
(local place-choice 75)
(local words-choice 79)
(local agree 1)
(local nobody-leaves (+ layout.slide 0xA44965))   ; or pages without a manager close by themselves
(local arsenal 592)                                 ; counted from 0
(local club (+ layout.slide 0x585260))
(local england-at (+ layout.slide 0xA3AF70))
(local club-size 0x5BA)
(local shortlist-at 0x179)
(local shortlist-step 5)
(local shortlist-size 16)
(local first-listed 100)
(local player-step 601)                           ; between the players put on the shortlist
(local off-middle 15)                               ; to click on one half of a button
;; Offers for players: how many have one, and for each the player, who offers, and how many do.
(local bid-count (+ layout.slide 0xA3AF24))
(local bids (+ layout.slide 0xA08168))
(local bid-size 0x341)
(local bidder-at 7)
(local bidders-at 0x340)

(fn open-page [state team shortlist? ?prepare]
  "The page of a team in both, and where that is for messages."
  (let [pair (pages.make-pair state (fn [bytes]
                                      (set (. bytes nobody-leaves) 1)
                                      (when ?prepare (?prepare bytes))))
        where (.. state ", team " team (if shortlist? ", shortlist" ""))]
    (pages.compare-endings pair (pages.begin pair search {:eax team :edx (if shortlist? 1 0)})
                           where)
    (values pair where)))

(fn close-page [pair where]
  "Leave the page, and compare all memory."
  (assert (pages.press pair controls.done (.. where ", done")) (.. where ": the page stays"))
  (pages.compare-everything pair))

(fn turn [pair number step where]
  "Click on the right half of a button, or with a step of -1 on the left one."
  (let [click (fn [game]
                (let [(x y) (driver.find-middle game number)]
                  (driver.click game (+ x (* step off-middle)) y)))]
    (pages.compare-endings pair (pages.act pair click) where)))

(fn check-pages [pair where]
  "Through the pages of a list as far as three clicks go, which can be too far, and back."
  (for [i 1 3] (pages.press pair controls.next (.. where ", next " i)))
  (for [i 1 3] (pages.press pair controls.previous (.. where ", previous " i))))

(fn check-choices [state team first last]
  "Each answer to the questions from one to another, with what it finds."
  (let [(pair where) (open-page state team false)]
    (for [place first last]
      (let [{: name : options} (. rules.questions place)
            control (+ controls.choice place -1)]
        (each [_ option (ipairs options)]
          (when (not= control words-choice)
            (turn pair control 1 (.. where ", " name))
            (pages.press pair controls.search (.. where ", " name ", search"))
            (when (= name :order) (check-pages pair (.. where ", " option)))))
        (check-pages pair (.. where ", " name))
        (turn pair control -1 (.. where ", " name ", back"))
        (when (not= control words-choice)
          (turn pair control 1 (.. where ", " name ", usual again")))))
    (pages.press pair controls.reset (.. where ", reset"))
    (pages.press pair controls.search (.. where ", search after reset"))
    (close-page pair where)))

(fn check-scouts [state team]
  "Each scout's advice, and another scout in his place, or not."
  (let [(pair where) (open-page state team false)]
    (for [i 1 5]
      (turn pair place-choice -1 (.. where ", scout from the last " i))
      (pages.press pair controls.search (.. where ", advice " i))
      (pages.press pair controls.appoint (.. where ", appoint " i))
      (pages.press pair agree (.. where ", appoint, yes " i))
      (when (not (driver.has-control? (. pair 1) controls.search))
        (pages.press pair controls.done (.. where ", appointed " i)))
      (check-pages pair (.. where ", advice " i)))
    (pages.press pair controls.appoint (.. where ", appoint"))
    (pages.press pair 0 (.. where ", appoint, no"))
    (close-page pair where)))

(fn check-words [state team words]
  "A search for a text, what follows it, and leaving the page after it."
  (let [(pair where) (open-page state team false)
        where (.. where ", `" words "`")]
    (turn pair words-choice 1 where)
    (pages.compare-endings pair (pages.act pair (fn [game] (driver.type-text game words))) where)
    (check-pages pair where)
    (turn pair 73 1 (.. where ", age"))
    (pages.press pair controls.search (.. where ", age, search"))
    (turn pair words-choice 1 (.. where ", no words"))
    (pages.press pair controls.search (.. where ", no words, search"))
    (turn pair words-choice 1 (.. where ", again"))
    (pages.compare-endings pair (pages.act pair (fn [game] (driver.type-text game words))) where)
    (close-page pair where)))

(fn check-skills [state team]
  "The page of the limits, and what is found within them. The search is remembered for later."
  (let [(pair where) (open-page state team false)
        press (fn [number] (pages.press pair number (.. where ", skills " number)))]
    (press controls.skills)
    (for [number 1 76] (press number))
    (each [_ [number count] (ipairs [[2 8] [1 1] [44 12] [43 1] [42 20] [41 22] [31 5] [59 9]])]
      (for [_ 1 count] (press number)))
    (press controls.done)
    (press controls.search)
    (check-pages pair (.. where ", skills"))
    (press controls.next)
    (press controls.search)
    (turn pair 71 1 where)
    (pages.press pair controls.done where)
    (pages.compare-endings pair (pages.begin pair search {:eax team :edx 0})
                           (.. where ", remembered"))
    (press controls.reset)
    (press controls.search)
    (press controls.skills)
    (press 2)
    (press controls.reset)
    (press controls.done)
    (close-page pair where)))

(fn check-ways [state team]
  "The pages of a player and of a club, and back."
  (let [(pair where) (open-page state team false)]
    (each [_ number (ipairs [controls.player (+ controls.player 15) controls.club])]
      (pages.press pair number (.. where ", opens " number))
      (pages.press pair controls.done (.. where ", back from " number)))
    (close-page pair where)))

(fn add-bid [guest player]
  "Let Arsenal have made an offer for a player."
  (let [count (memory.read-i16 guest bid-count)
        at (+ bids (* count bid-size))]
    (memory.write-u16 guest at player)
    (memory.write-u16 guest (+ at bidder-at) arsenal)
    (set (. guest.bytes (+ at bidders-at)) 1)
    (memory.write-u16 guest bid-count (+ count 1))))

(fn fill-shortlist [bytes]
  "Put players from everywhere on Arsenal's shortlist, one of them with an offer."
  (add-bid {: bytes} (+ first-listed player-step))
  (for [i 0 (- shortlist-size 1)]
    (memory.write-u16 {: bytes} (+ club (* arsenal club-size) shortlist-at (* i shortlist-step))
                      (+ first-listed (* i player-step)))))

(fn check-national [state]
  "A national team, which has no money and no scouts, and looks for players of its country."
  (let [england (memory.read-i16 (. (pages.make-pair state) 1 :memory) england-at)
        (pair where) (open-page state england false)]
    (check-pages pair where)
    (each [_ _ (ipairs (. rules.questions 6 :options))]
      (turn pair place-choice 1 (.. where ", place"))
      (pages.press pair controls.search (.. where ", place, search")))
    (pages.press pair controls.reset (.. where ", reset"))
    (close-page pair where)))

(fn check-shortlist [state]
  "The shortlist, and to take players off it."
  (let [(pair where) (open-page state arsenal true fill-shortlist)
        press (fn [number] (pages.press pair number (.. where ", button " number)))]
    (press controls.player)
    (press controls.done)
    (press controls.club)
    (press controls.done)
    (press controls.remove)
    (press controls.remove)
    (each [_ answer (ipairs [agree 0 agree])]
      (press controls.remove)
      (press (+ controls.player 2))
      (press answer)
      (when (= answer agree) (press controls.done)))
    (press controls.reset)
    (press controls.search)
    (close-page pair where)))

(fn check-removing [state]
  "While a click on a name takes it off the list, it never opens the player's page, not even after
another page. The original forgets that."
  (let [(pair where) (open-page state arsenal true fill-shortlist)
        [_ port] pair]
    (each [_ number (ipairs [controls.remove controls.skills controls.done controls.player])]
      (driver.press port number))
    (let [shown (table.concat (driver.list-numbers port) " ")]
      (assert (= shown "0 1") (.. where ": no question but controls " shown)))
    (pages.close pair)))

(fn check-ages [state]
  "The ages that are found are those on the button, which the original has wrong."
  (let [game (live-game.read (. (states.restore state) :memory))
        get-age (fn [{: born}] (calendar.count-years born game.today))
        answers {: get-age :estimate-value (fn [] 0)}
        criteria (rules.reset :anywhere)]
    (each [age [youngest oldest] (pairs {:15-19 [15 19] :15-24 [15 24] :25-29 [25 29]})]
      (set criteria.age age)
      (let [found (rules.find game {:team (+ arsenal 1) :words "" : criteria} answers)
            ages (collect [_ number (ipairs found)]
                   (values (get-age (. game.players number)) true))]
        (assert (and (. ages oldest) (. ages (+ youngest 1))) (.. age ": some are missing"))
        (each [found-age (pairs ages)]
          (assert (<= youngest found-age oldest) (.. age " finds one of " found-age)))))))

(fn run [?part ?state]
  "One part, or all of them in one state of the game: `finds`, `orders`, `words` or `others`."
  (let [state (or ?state :match-day)
        wanted? (fn [part] (or (not ?part) (= ?part part)))]
    (when (wanted? :finds) (check-choices state arsenal 1 5))
    (when (wanted? :orders) (check-choices state arsenal 6 9))
    (when (wanted? :words)
      (each [_ words (ipairs ["ar" "A.SH" "adams t" "wright,i" "ian wr"])]
        (check-words state arsenal words)))
    (when (wanted? :others)
      (check-scouts state arsenal)
      (check-skills state arsenal)
      (check-ways state arsenal)
      (check-national state)
      (check-removing state)
      (check-ages state)
      (check-shortlist state))))

{: run}
