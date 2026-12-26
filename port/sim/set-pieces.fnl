;; set-pieces.fnl -- Whom a computer manager makes captain, and whom he lets take the set pieces.
;;
;; Where a person leads the team but leaves the choice to the computer, chance has a say in it.

(local calendar (require :sim.calendar))
(local lineups (require :sim.lineup))
(local skills (require :sim.skills))
(local teams (require :sim.teams))
(local {: cut} (require :sim.suitability))

(local nobody 255)               ; captain, where nobody plays
(local no-taker -1)
(local captain-luck 8)
(local taker-luck 100)
(local most-strangeness 21)      ; what it costs to be from another part of the world

(fn list-players [game {: club : shirt-count &as lineup}]
  "The numbers of the shirts that play, with who wears them."
  (fcollect [shirt 1 shirt-count]
    (when (lineups.plays? lineup shirt)
      {: shirt :player (. game.players (. club.shirts shirt))})))

(fn from-elsewhere? [game number player]
  "Is he from another part of the world than his team? For the first team of a country the original
looks this up in the wrong place, and finds region 0."
  (let [{: clubs} game
        {: nation : under-21-team} (. clubs number)
        continent? (and (teams.national? game number) (not under-21-team))
        home-region (if continent? 0 (. clubs nation :region))]
    (not= (. clubs player.nation :region) home-region)))

(fn rate-captain [game number player luck]
  "How good a captain he makes: experience, and being at home and settled there."
  (let [limit (skills.limit-by-age player (calendar.count-years player.born game.today) :experience)
        {: influence : morale : consistency : settled : adaptability} player
        basis (cut (/ (+ (* 8 influence) morale consistency (cut (/ settled 2))) 12))
        strangeness (if (from-elsewhere? game number player)
                        (- most-strangeness (math.min adaptability limit)) 0)]
    (math.min limit (- (+ basis luck) strangeness))))

(fn rate-penalties [player]
  "How good he is at penalties."
  (+ (* 10 player.shooting) player.usual-level))

(fn rate-corners [player]
  "How good he is at corners. Those who shoot or head well are needed in front of the goal."
  (let [{: creativity : set-pieces : shooting : heading : usual-level} player]
    (- (+ (* 6 creativity) (* 4 set-pieces)) (* 5 shooting) (* 5 heading))))

(fn rate-free-kicks [player]
  "How good he is at free kicks."
  (* 5 (+ player.shooting player.set-pieces (* 2 (cut (/ player.usual-level 10))))))

(fn choose-best [list score]
  "The shirt with the highest of the ratings called `score`, the first one of equals; or nil."
  (let [best (accumulate [?best nil _ rated (ipairs list)]
               (if (and ?best (<= (. rated score) (. ?best score))) ?best rated))]
    (?. best :shirt)))

(fn choose-captain [game number lineup draw]
  "Name a captain. `draw` gives a random number from 0 to below the one that it gets."
  (let [{: club} lineup
        luck (if (teams.led-by-human? game number)
                 (fn [] (- (draw captain-luck) (draw captain-luck)))
                 (fn [] 0))]
    (set club.captain
         (or (choose-best (icollect [_ {: shirt : player} (ipairs (list-players game lineup))]
                            {: shirt :rating (rate-captain game number player (luck))})
                          :rating)
             nobody))
    (set club.captain-chosen true)))

(fn choose-takers [game number lineup draw]
  "Name who takes penalties, corners and free kicks."
  (let [{: club} lineup
        luck (if (teams.led-by-human? game number) (fn [] (draw taker-luck)) (fn [] 0))
        rated (icollect [_ {: shirt : player} (ipairs (list-players game lineup))]
                {: shirt
                 :penalties (+ (rate-penalties player) (luck))
                 :corners (+ (rate-corners player) (luck))
                 :free-kicks (+ (rate-free-kicks player) (luck))})]
    (each [_ duty (ipairs [:penalties :corners :free-kicks])]
      (set (. club duty) (or (choose-best rated duty) no-taker)))
    (each [i (ipairs club.next-penalties)] (set (. club.next-penalties i) no-taker))))

{: choose-captain : choose-takers}
