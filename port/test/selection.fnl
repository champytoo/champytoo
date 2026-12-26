;; selection.fnl -- The port has to rate players and choose teams as the original does.
;;
;;     luajit port/test/run.lua selection ratings in-match   # in a state: players at many places
;;     luajit port/test/run.lua selection teams match-day    # and the teams of all clubs

(local live-game (require :host.live-game))
(local live-match (require :host.live-match))
(local machine (require :host.machine))
(local memory (require :host.memory))
(local layout (require :host.layout))
(local selection-bridge (require :host.selection-bridge))
(local states (require :test.states))
(local teams (require :sim.teams))
(local foreigners (require :sim.foreigners))
(local suitability (require :sim.suitability))

(local rate-listing 0x742B8)
(local choose-listing 0x704A0)
(local foreign-listing 0x67C60)
(local random-listing 0x1E3C8)
(local random-state (+ layout.slide 0xF6ED8))
(local clubs-start (+ layout.slide 0x585260))
(local club-size 0x5BA)
(local (phase-at squad-size-at) (values 0x177 0x120))
(local fewest-players 11)
(local wish-count 5)
(local human-rounds 100)         ; there chance has a say
(local team-size 11)
(local match-count 300)
(local statuses [:bench :replaced :carried-off :sent-off :injured :playing :came-on])
(local minute-at (+ layout.slide 0xA41EBC))
(local (levels-start level-size levels-side-size) (values (+ layout.slide 0x10E972) 0xF5 0xF50))
(local teams-in-match [(+ layout.slide 0xA42B1E) (+ layout.slide 0xA42B20)])
(local most-places 30)
(local place-count 31)
(local (for-team for-bench) (values 2 3))         ; how the original names what a rating is for
(local none 0xFF)
(local places-each 6)            ; of the places, for each player
(local shirt-count 17)
(local rating-rounds 20)         ; each player in one of them

(fn as-short [answer]
  "The signed 16-bit number that a routine has returned."
  (bit.arshift (bit.lshift answer 16) 16))

(fn make-up-match [{:memory guest}]
  "Turn the match of the state into another one, some way in, with whatever may have happened."
  (let [match-now (live-match.read guest)]
    (memory.write-u16 guest minute-at (math.random 0 100))
    (each [_ side (ipairs [:home :away])]
      (each [name highest (pairs {:importance 20 :sent-off 2 :substitutions 3})]
        (set (. match-now (.. side "-" name)) (math.random 0 highest)))
      (each [shirt entry (ipairs (. match-now (.. side "-entries")))]
        (let [first-status (if (<= shirt team-size) 1 0)]
          (set entry.status (. statuses (math.random (+ first-status 1) (length statuses)))))
        (set entry.minute-on (if (= entry.status :came-on) (math.random 1 90) 0))
        (memory.write-u16 guest (+ levels-start (* level-size (- shirt 1))
                                   (if (= side :away) levels-side-size 0))
                          (math.random 0 200))))
    (live-match.write guest match-now)))

(fn compare-rating [game make-rater number side i]
  "Compare the rating of a player for one of many places, runs, shirts and uses."
  (let [place (% (+ number (* i 5)) place-count)
        run (if (= 0 (% i 3)) place (% (+ place i) most-places))
        shirt (% (+ number i) shirt-count)
        bench? (= i places-each)
        original (as-short (game:call rate-listing
                                      {:eax (- number 1) :edx place :ebx run
                                       :ecx (if bench? for-bench for-team)}
                                      side (if (= shirt 0) none shirt)))
        ours ((make-rater number (when (< 0 shirt) shirt)) place run bench?)]
    (when (not= original ours)
      (error (string.format "player %d at %d, running to %d, shirt %d%s: %s, not %s" number
                            place run shirt (if bench? " for the bench" "") ours original) 0))))

(fn check-ratings [game]
  "Compare ratings of all players in made-up matches."
  (for [round 1 rating-rounds]
    (make-up-match game)
    (let [now (live-game.read-little game.memory)
          match-now (live-match.read game.memory)
          raters (icollect [_ side (ipairs [:home :away])]
                   ;; Between matches there may be no teams.
                   (let [team (or (. match-now side) 1)
                         occasion (suitability.make-occasion now match-now team side)]
                     (fn [...] (suitability.make-rater occasion ...))))]
      (for [number round (+ now.player-count 20) rating-rounds]
        (let [side (% (math.floor (/ number rating-rounds)) 2)]
          (for [i 1 places-each]
            (compare-rating game (. raters (+ side 1)) number side i)))))))

(fn check-foreigners [game]
  "Compare who counts as a foreigner, for every player in a club of each country that the rule
names or that has leagues."
  (let [now (live-game.read game.memory)
        countries (icollect [_ {:nations [nation]} (pairs now.countries)] nation)
        _ (each [_ nation (pairs now.nations)] (table.insert countries nation))
        teams (icollect [_ nation (ipairs countries)]
                (accumulate [?found nil i club (ipairs now.clubs) &until ?found]
                  (when (= nation club.nation) i)))]
    (each [_ team (ipairs teams)]
      (for [number 1 now.player-count]
        (let [original (game:call foreign-listing {:eax (- number 1) :edx (- team 1)})]
          (when (not= (foreigners.foreign? now (. now.players number) team)
                      (not= 0 (bit.band original 0xFF)))
            (error (string.format "player %d in team %d" number team) 0)))))))

(fn read-choice [game club-at]
  "What the choice of a team changes: the club and the random numbers to come."
  (.. (memory.read-string game.memory club-at club-size)
      (memory.read-string game.memory random-state 4)))

(fn put-back [game club-at choice]
  "Make undone what `read-choice` found."
  (memory.write-string game.memory club-at (choice:sub 1 club-size))
  (memory.write-string game.memory random-state (choice:sub (+ club-size 1))))

(fn describe-difference [original ours]
  "The first byte in which two choices differ."
  (faccumulate [?text nil i 1 (length original) &until ?text]
    (when (not= (original:byte i) (ours:byte i))
      (string.format "byte %x is %d, not %d" (- i 1) (ours:byte i) (original:byte i)))))

(fn compare-choice [game number side in-match? wish]
  "Let the original and the port choose the team of a club from the same start."
  (let [club-at (+ clubs-start (* club-size (- number 1)))
        registers {:eax (- number 1) :edx side :ebx (if in-match? 1 0) :ecx wish}
        before (read-choice game club-at)]
    (game:call choose-listing registers)
    (let [original (read-choice game club-at)]
      (put-back game club-at before)
      (selection-bridge.choose game registers)
      (let [?difference (describe-difference original (read-choice game club-at))]
        (when ?difference
          (error (string.format "club %d, side %d, %s, wish %d: %s" number side
                                (if in-match? "in the match" "before it") wish ?difference) 0)))
      (put-back game club-at before))))

(fn check-teams [game]
  "Compare the choices of all clubs, as if each were about to play in the match of the state."
  (let [bytes game.memory.bytes
        now (live-game.read game.memory)
        clubs (length now.clubs)
        human-teams (fn [number] (teams.led-by-human? now number))]
    (for [number 1 clubs]
      (let [at (+ clubs-start (* club-size (- number 1)))
            phase (. bytes (+ at phase-at))
            side (% (math.floor (/ number 2)) 2)]
        (when (<= fewest-players (. bytes (+ at squad-size-at)))
          (when (= 0 (% number 5)) (make-up-match game))
          (memory.write-u16 game.memory (. teams-in-match (+ side 1)) (- number 1))
          (set (. bytes (+ at phase-at)) (% number 2))
          (for [round 1 (if (human-teams number) human-rounds wish-count)]
            (compare-choice game number side false (% round wish-count))
            (game:call random-listing {:eax 1}))
          (set (. bytes (+ at phase-at)) phase))))))

(fn check-match [game]
  "Compare what both teams of the match that is on would change, in many made-up situations."
  (let [{: home : away} (live-match.read game.memory)]
    (for [i 1 match-count]
      (make-up-match game)
      (compare-choice game home 0 true (% i wish-count))
      (compare-choice game away 1 true (% i wish-count)))))

(fn run [part state]
  "Check one part in one state."
  (let [game (states.restore state {:original-pages? true})
        _ (math.randomseed 1)
        check (. {:ratings check-ratings :teams check-teams :match check-match
                  :foreigners check-foreigners} part)
        {: reason : message} (machine.start game (fn [] (check game)))]
    (when (not= reason :returned) (error (or message reason) 0))))

{: run}
