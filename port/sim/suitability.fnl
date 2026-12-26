;; suitability.fnl -- How well a player suits a place in a team, for the match that it has today.
;;
;; The places are explained in `formations.fnl`. How good a player is comes from what is known of
;; him, so his reputation counts, and never his ability itself. 200 is about the best that there is.

(local teams (require :sim.teams))

(local goal-place 0)
(local lines [:sweeper :defender :anchor :midfielder :support :attacker])  ; from the own goal on
(local line-width 5)
(local true-goalkeeper 2)
(local (by-line by-side most-by-side) (values 60 40 80))      ; points for a skill of 1
(local in-goal 120)
(local never -1000)
(local scale 200)
(local bench-share (/ 5 3))
(local great-match 15)            ; importance; below it there is room for the young
(local most-importance 20)
(local few-games 10)
(local usual-morale 10)
(local usual-running 30)          ; what three average skills give for a run to another place
(local settling-time 60)          ; minutes: only then does his play today count in full
(local percent 100)
(local early-goalkeeper-share 5)
(local unknown-player 100)
;; What an injury costs by its days at least. The last is no cost but all that is left of him.
(local injuries [{:days 15 :left -250} {:days 8 :cost 70} {:days 4 :cost 40} {:days 1 :cost 10}])

(fn cut [number]
  "Without its fraction, towards 0."
  (if (< number 0) (math.ceil number) (math.floor number)))

(fn make-occasion [game live-match number side]
  "What there is to know about today for a team, to rate its players."
  (let [club (. game.clubs number)
        home? (= side :home)]
    {: game
     : live-match
     :entries (if home? live-match.home-entries live-match.away-entries)
     :importance (if home? live-match.home-importance live-match.away-importance)
     :national? (teams.national? game number)
     :plays? (not= club.match-phase :none)
     :friendly? (= true (. game.friendlies live-match.competition))}))

(fn rate-half-side [side central]
  "Points for a place between the side and the center."
  (math.min most-by-side (+ (* side (/ by-side 2)) (* central by-side))))

(fn rate-side [player place]
  "Points for the side of the pitch."
  (let [column (% (- place 1) line-width)]
    (if (= column 0) (* player.left-sided by-side)
        (= column 1) (rate-half-side player.left-sided player.central)
        (= column 2) (* player.central by-side)
        (= column 3) (rate-half-side player.right-sided player.central)
        (* player.right-sided by-side))))

(fn rate-place [player place for-bench?]
  "Points for the line that a place is in, and for its side; for the bench only the line counts."
  (let [goalkeeper player.goalkeeper
        goal? (= place goal-place)
        fits? (if goal? (< 0 goalkeeper) (not= goalkeeper true-goalkeeper))
        by-place (if (not fits?) never
                     goal? in-goal
                     (* by-line (. player (. lines (math.ceil (/ place line-width))))))]
    (if for-bench? (cut (* by-place bench-share))
        (not fits?) (+ by-place never)
        goal? (+ by-place most-by-side)
        (+ by-place (rate-side player place)))))

(fn mix [one other share whole]
  "Something between two numbers: `share` parts of `whole` of the first."
  (cut (/ (+ (* one share) (* other (- whole share))) whole)))

(fn add-form [reputation form]
  "How good someone with this reputation is taken to be while he plays like this."
  (cut (/ (+ (* 2 form) (* 3 reputation)) 4)))

(fn rate-player [{: game : importance : national? : plays? : friendly?} player]
  "How good he is taken to be, whatever his place."
  (let [{: reputation} player]
    (+ (if national? (if (and plays? friendly?) reputation
                         (add-form reputation player.national-form))
           (and plays? (< importance great-match))
           (mix reputation player.potential importance most-importance)
           (and (<= game.seasons-begun 1) (< player.league-games few-games))
           (mix reputation player.usual-level 1 2)
           (add-form reputation player.form))
       (- player.morale usual-morale))))

(fn on-pitch? [{: status}]
  "Does whoever has this entry play now?"
  (or (= status :playing) (= status :came-on)))

(fn combine [place points level minute ?entry]
  "One number from the points for the place and from how good he is; with an entry in the match also
from how he plays today, or for a substitute from how much of it is over."
  (if (< points 0) (+ points level)
      (and ?entry (on-pitch? ?entry))
      (let [share (math.min settling-time (- minute ?entry.minute-on))]
        (cut (/ (* points (mix (math.max 0 ?entry.level) level share percent)) scale)))
      (and ?entry (= ?entry.status :bench))
      (let [now (cut (/ (* level (math.min settling-time minute)) percent))
            value (cut (/ (* points now) scale))]
        (if (= place goal-place) (cut (/ value early-goalkeeper-share)) value))
      (cut (/ (* points level) scale))))

(fn find-injury [days]
  "What an injury means that lasts for some days; nil for none."
  (accumulate [?found nil _ injury (ipairs injuries) &until ?found]
    (when (<= injury.days days) injury)))

(fn count-tiredness [{: fitness : condition}]
  "What tiredness takes from a rating, as a number below 0."
  (+ (cut (/ (- fitness percent) 2))
     (cut (/ (- (cut (/ condition percent)) percent) 2))))

(fn make-rater [occasion number ?shirt]
  "A function that says how well the player with this number suits a place, from which he runs to
another, in the team or on the bench. `?shirt` is what he wears in the match that is on."
  (let [{: game} occasion
        player (. game.players number)
        level (rate-player occasion player)
        minute occasion.live-match.minute
        ?entry (when ?shirt (. occasion.entries ?shirt))
        running (- (+ player.stamina player.positioning player.off-the-ball) usual-running)
        made-up? (and (< game.player-count number) (= player.goalkeeper 0))
        ?injury (when (not game.setting-up?) (find-injury player.days-injured))
        health (if game.setting-up? 0
                   (- (count-tiredness player) (or (?. ?injury :cost) 0)))
        (in-team on-bench) (values {} {})]       ; what was worked out already, by place
    (fn rate-standing [place for-bench?]
      "The rating without running and health; nil if he is nothing at all there."
      (let [points (rate-place player place for-bench?)]
        (when (not= points 0)
          (- (combine place points level minute ?entry)
             (if (and made-up? (not= place goal-place)) unknown-player 0)))))
    (fn [place run for-bench?]
      (let [known (if for-bench? on-bench in-team)]
        (when (= nil (. known place))
          (set (. known place) (or (rate-standing place for-bench?) false)))
        (let [standing (. known place)]
          (+ health (if (?. ?injury :left) ?injury.left
                        (not standing) 0
                        (= run place) standing
                        (+ standing running))))))))

{: cut : make-occasion : on-pitch? : make-rater}
