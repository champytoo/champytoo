;; squad.fnl -- The port's page of a team against the original's.
;;
;;     luajit port/test/run.lua squad                       two teams, on two days
;;     luajit port/test/run.lua squad teams                 some teams from everywhere
;;     luajit port/test/run.lua squad teams main 20         every 20th team
;;     luajit port/test/run.lua squad pages season/1998-03  any other state, such as of the season

(local driver (require :test.driver))
(local layout (require :host.layout))
(local live-game (require :host.live-game))
(local memory (require :host.memory))
(local squad (require :sim.squad))
(local pages (require :test.pages))
(local setup (require :test.setup))
(local snapshot (require :host.snapshot))
(local states (require :test.states))
(local controls (. (require :ui.squad) :controls))

(local show-squad 0x76154)
(local squad-control 2)                             ; in the main menu, and then the first team
(local first-choice 0)
(local clubs (+ layout.slide 0x585260))
(local club-size 0x5BA)
(local club-count (+ layout.slide 0xA3AF6A))
(local reserves-at 0x51)
(local nobody-leaves (+ layout.slide 0xA44965))     ; or pages without a manager close by themselves
(local open-teams (+ layout.slide 0xA44964))
(local dashes (+ layout.slide 0xEC5C4))
(local arsenal 592)                                 ; counted from 0
(local england 755)
(local topic-count 12)
(local first-team 5)                                ; those before are no real teams
(local usual-step 211)
(local most-lenders 4)
(local arsenal-roles (+ clubs (* 592 club-size) 0x167))    ; the captain, and so on
(local roles {0 2 2 3 4 2 14 8})                          ; how far after that, whose shirt
(local left-half 20)                                ; a place across, in the button of the topic

(fn prepare [bytes]
  "Let pages wait for the player although nobody has a team, and the original write three dashes for
a player who loses his shirt, as it does for the others without one. Name a captain and others."
  (set (. bytes nobody-leaves) 1)
  (set (. bytes (+ dashes 2)) (string.byte "-"))
  (each [offset shirt (pairs roles)] (set (. bytes (+ arsenal-roles offset)) shirt)))

(fn open-team [pair team where]
  "Show the page of a team, numbered from 0, in both; true if there is one."
  (not (pages.compare-endings pair (pages.begin pair show-squad {:eax team}) where)))

(fn press-left [game]
  "Click on the left half of the button for the topic."
  (let [(_ y) (driver.find-middle game controls.topic)]
    (driver.click game left-half y)))

(fn check-topics [pair where]
  "Go through all that the list can tell, there and back."
  (for [i 1 topic-count] (pages.press pair controls.topic (.. where ", topic " i)))
  (for [i 1 topic-count]
    (pages.compare-endings pair (pages.act pair press-left) (.. where ", topic back " i))))

(fn drag [pair from ?to where]
  "Drag a control onto another, or onto none."
  (let [move (fn [game]
               (if ?to (driver.drag game from ?to)
                   (let [(x y) (driver.find-middle game from)]
                     (driver.drag-to game x y 320 88))))]
    (pages.compare-endings pair (pages.act pair move) where)))

(fn check-shirts [pair]
  "Give shirts to players, exchange them, and take them away."
  (each [i [from ?to] (ipairs [[64 0] [65 3] [66 5] [3 5] [64 7] [74 33] [0 12] [75 14] [65 14]
                               [14 65] [12 3] [79 20] [14 20] [20 nil] [66 nil] [66 66] [9 1]
                               [5 5] [68 40]])]
    (drag pair from ?to (.. "shirt " i)))
  (pages.press pair controls.topic "a topic after the shirts"))

(fn first-page? [game]
  "Does it show the page of the team that it began with?"
  (and (= 1 (. game.memory.bytes open-teams)) (driver.has-control? game controls.topic)))

(fn follow-buttons [pair where]
  "Open each page that a button leads to, and come back."
  (each [_ number (ipairs [controls.general controls.related controls.tactics controls.competition
                           controls.opposition controls.meeting controls.last-match
                           controls.fixtures controls.tables controls.name])]
    (let [where (.. where ", button " number)]
      (pages.press pair number where)
      (var steps 0)
      (while (not (first-page? (. pair 1)))
        (set steps (+ steps 1))
        (assert (< steps 30) (.. where ": no way back"))
        (pages.press pair controls.done (.. where ", back"))))))

(fn turn-to-topic [pair number where]
  "Choose what the list tells, the shorter way round."
  (if (< number (/ topic-count 2))
      (for [_ 1 number] (pages.press pair controls.topic where))
      (for [_ number (- topic-count 1)]
        (pages.compare-endings pair (pages.act pair press-left) where))))

(fn list-lenders [guest]
  "A few teams with a player who is on loan elsewhere."
  (let [game (live-game.read guest)
        found {}]
    (for [i 1 game.player-count]
      (let [player (. game.players i)]
        (when (and player.club (squad.lent-out? game player.club player)
                   (squad.has-player? (. game.clubs player.club) i))
          (set (. found (- player.club 1)) true))))
    (let [teams (icollect [team _ (pairs found)] team)]
      (table.sort teams)
      (fcollect [i 1 most-lenders] (. teams i)))))

(fn check-teams [state step]
  "Every so many teams from everywhere, some with reserves, and some that lend players out, each
about something else."
  (let [pair (pages.make-pair state prepare)
        guest (. pair 1 :memory)
        count (memory.read-i16 guest club-count)
        teams (fcollect [team first-team (- count 1) step] team)
        with-reserves (fcollect [team first-team (- count 1)]
                        (when (<= 0 (memory.read-i16 guest (+ clubs (* team club-size)
                                                              reserves-at)))
                          team))]
    (for [i 1 (length with-reserves) (math.ceil (/ step 50))]
      (table.insert teams (. with-reserves i)))
    (each [_ team (ipairs (list-lenders guest))] (table.insert teams team))
    (each [i team (ipairs teams)]
      (let [where (.. state ", team " team)]
        (when (open-team pair team where)
          (when (driver.has-control? (. pair 1) controls.topic)      ; or it is a message
            (turn-to-topic pair (% i topic-count) where))
          (pages.press pair controls.done where))))
    (pages.compare-everything pair)))

(fn check-team [state team]
  "Everything on one page."
  (let [pair (pages.make-pair state prepare)
        where (.. state ", team " team)]
    (open-team pair team where)
    (check-topics pair where)
    (when (driver.draggable? (. pair 1) controls.shirt) (check-shirts pair))
    (follow-buttons pair where)
    (assert (pages.press pair controls.done where) "the page stays")
    (pages.compare-everything pair)))

(fn check-held-button []
  "A button that is held while a page opens clicks nothing there."
  (let [pair (pages.make-pair :main prepare)]
    (each [_ number (ipairs [squad-control first-choice controls.done])]
      (each [_ game (ipairs pair)] (driver.hold game number))
      (pages.compare-pages pair (.. "holding the button on " number)))))

(fn check-snapshot []
  "Going on from a snapshot of a player's page shows the page of his team, and that leads to him."
  (let [path (.. (setup.make-folder) "/snapshot")
        game (states.restore :main)
        other (driver.attach (setup.make-game))]
    (each [_ number (ipairs [squad-control first-choice controls.name])] (driver.press game number))
    (snapshot.save game path)
    (snapshot.restore other path)
    (driver.continue other)
    (driver.press game controls.done)
    (pages.compare-pages [game other] "after going on")
    (assert (= 1 (. other.memory.bytes open-teams)) "a page is counted that is not open")
    (each [_ either (ipairs [game other])] (driver.press either controls.name))
    (pages.compare-pages [game other] "the player after going on")))

(fn run [?part ?state ?step]
  "Go through a part of it."
  (if (= ?part :teams) (check-teams (or ?state :main) (or (tonumber ?step) usual-step))
      (do (each [_ state (ipairs (if ?state [?state] [:main :match-day]))]
            (check-team state arsenal)
            (check-team state england))
          (when (not ?state) (check-snapshot) (check-held-button)))))

{: run}
