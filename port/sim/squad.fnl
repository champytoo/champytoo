;; squad.fnl -- The players of a team: how to compare them, and who wears which shirt.
;;
;; The first `:squad-size` places of a club's `:squad` have its players, in the order last shown.
;; `:shirts` has who wears each number, from 1; players without a number do not take part.

(local calendar (require :sim.calendar))
(local positions (require :sim.positions))
(local teams (require :sim.teams))

(local lineup-size 11)
(local shirt-count 16)
(local most-marked 3)
(local far-off 3000)             ; days: later than any contract ends
(local condition-scale 10000)
(local levels 5)                 ; the highest of six, from 0, for morale and form
(local roles [:captain :corners :free-kicks :penalties])

(fn list-players [{: squad : squad-size}]
  "The numbers of the players of a club."
  (fcollect [i 1 squad-size] (. squad i)))

(fn lent-out? [game number player]
  "Does a player of this club play for another one now?"
  (and (not (teams.national? game number)) player.on-loan (not= number player.loan-club)))

(fn borrowed? [game number player]
  "Does the club have the player only for a while?"
  (and (not (teams.national? game number)) player.on-loan (= number player.loan-club)))

(fn truncate [number]
  "Without its fraction."
  (if (< number 0) (math.ceil number) (math.floor number)))

(fn get-form [{: form}]
  "Which of the six levels his form is at."
  (math.max 0 (math.min levels (- (truncate (/ (* form 3) 10)) 17))))

(fn get-average-rating [games sum]
  "In hundredths, or 0 without a game."
  (if (= games 0) 0 (truncate (/ (* sum 100) games))))

(fn measure [game player topic national?]
  "The number by which a page about a `topic` lists the player. For a national team it counts what
he did for his country. The topic `:value` is not known here."
  (case topic
    :positions (positions.rank player)
    :condition (if (= 0 player.days-injured)
                   (truncate (/ (* player.condition player.fitness) condition-scale)) 0)
    :morale (truncate (/ player.morale 4))
    :form (get-form player)
    :ratings (if national?
                 (get-average-rating player.national-games player.national-rating-sum)
                 (get-average-rating player.games player.rating-sum))
    :goals (if national? player.national-goals player.season-goals)
    :assists (if national? player.national-assists player.assists)
    :best-man (if national? player.national-best-man player.best-man)
    :discipline (if national? 0 player.discipline)
    :contracts (math.max 0 (- far-off (calendar.count-days game.today player.contract-ends)))
    :wages (if player.contract-over 0 player.wage)))

(fn sort [club measures]
  "Put the players with the greatest number first. `measures` is in the same order, and stays so.
This way of sorting is the original's, because others leave equal ones in another order."
  (for [i 1 (- club.squad-size 1)]
    (for [j (+ i 1) club.squad-size]
      (when (< (. measures i) (. measures j))
        (each [_ list (ipairs [club.squad measures])]
          (let [kept (. list i)]
            (set (. list i) (. list j))
            (set (. list j) kept)))))))

(fn find-best [game club]
  "The players with the highest reputation, up to three, as a set of their numbers."
  (let [best {}]
    (for [_ 1 most-marked]
      (var ?next nil)
      (each [_ number (ipairs (list-players club))]
        (when (and (not (. best number)) (<= number game.player-count)
                   (or (= nil ?next) (< (. game.players ?next :reputation)
                                        (. game.players number :reputation))))
          (set ?next number)))
      (when ?next (set (. best ?next) true)))
    best))

(fn find-shirt [club player]
  "The number that a player wears, or nil."
  (faccumulate [?shirt nil shirt 1 shirt-count &until ?shirt]
    (when (= player (. club.shirts shirt)) shirt)))

(fn swap-roles [club shirt other]
  "Let the captain and those who take set pieces stay the same persons when two change numbers."
  (each [_ role (ipairs roles)]
    (let [wearer (. club role)]
      (if (= wearer shirt) (set (. club role) other)
          (= wearer other) (set (. club role) shirt)))))

(fn has-player? [club player]
  "Is he in the squad?"
  (accumulate [found? false _ number (ipairs (list-players club)) &until found?]
    (= number player)))

(fn give-shirt [club shirt player]
  "Let the player wear a number. Whoever has it gets the one that the player had, if any."
  (let [?wearer (. club.shirts shirt)
        ?before (find-shirt club player)]
    (when ?before
      (if (and ?wearer (has-player? club ?wearer))
          (do (set (. club.shirts ?before) ?wearer)
              (when (and (<= shirt lineup-size) (<= ?before lineup-size))
                (swap-roles club shirt ?before)))
          (set (. club.shirts ?before) nil)))
    (set (. club.shirts shirt) player)))

{: list-players
 : lent-out?
 : borrowed?
 : measure
 : sort
 : find-best
 : find-shirt
 : has-player?
 : give-shirt}
