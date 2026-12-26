;; selection.fnl -- The computer chooses a team: the formation, who plays where, and the bench.
;;
;; Each formation that the manager may use is filled with the players who suit it best, and the one
;; with the best team is taken. How well a player suits a place is in `suitability.fnl`.

(local {: foreign?} (require :sim.foreigners))
(local formations (require :sim.formations))
(local lineups (require :sim.lineup))
(local set-pieces (require :sim.set-pieces))
(local {: cut : make-occasion : on-pitch? : make-rater} (require :sim.suitability))

(local team-size 11)
(local first-on-bench (+ team-size 1))
(local reserve-goalkeeper 13)     ; the shirt; he comes on in goal or not at all
(local goal-place 0)
(local goal-weight 1000)
(local line-width 5)
(local usual-formations {:first 7 :last 15})
(local (first-style last-style) (values 1 3))
(local habit-kinds 3)            ; a club is open to every third of the unusual formations

;; What a team may want from the match. Each has the formations that suit it, by number; what
;; defending, midfield play and attacking are worth to it; and what the manager's usual formation is
;; worth, in percent.
(local wishes {:defend-all-out {:first 1 :last 1 :worth [6 2 1] :habit 105}
               :defend {:first 2 :last 6 :worth [4 4 1] :habit 105}
               :play {:first 7 :last 15 :worth [3 3 3] :habit 115}
               :attack {:first 14 :last 16 :worth [1 4 4] :habit 105}
               :attack-all-out {:first 16 :last 19 :worth [1 2 6] :habit 105}})

;; What each line of the pitch does for defending, midfield play and attacking.
(local line-shares [[50 25 15] [40 40 9] [20 28 28] [10 15 20] [0 1 10] [0 0 1]])

(local use-counters {:home :home-substitutions :away :away-substitutions})
(local lost-counters {:home :home-sent-off :away :away-sent-off})

(fn make-raters [occasion squad in-match?]
  "For each player of the squad, the function that rates him at a place."
  (collect [_ number (ipairs squad)]
    (values number (make-rater occasion number
                               (when in-match? (. occasion.game.players number :match-shirt))))))

(fn get-entry [{: players : entries} number]
  "What a player of the squad has done in the match so far."
  (. entries (. players number :match-shirt)))

(fn available? [players entries in-match? number]
  "Can he play? During the match only someone who is on the pitch or the bench."
  (let [{: unavailable : match-shirt} (. players number)]
    (and (not unavailable)
         (or (not in-match?)
             (and (not= match-shirt 0)
                  (let [entry (. entries match-shirt)]
                    (or (= entry.status :bench) (on-pitch? entry))))))))

(fn allowed-at? [{: players : in-match?} number place]
  "May someone who is available play at this place?"
  (or (= place goal-place) (not in-match?)
      (not= reserve-goalkeeper (. players number :match-shirt))))

(fn wears-shirt? [{: club} number]
  "Has he got a shirt already?"
  (faccumulate [found? false shirt 1 (length club.places) &until found?]
    (= number (. club.shirts shirt))))

(fn rate-at [{: club : raters} number shirt]
  "How well a player suits the place of a shirt."
  ((. raters number) (. club.places shirt) (. club.runs shirt) (< team-size shirt)))

(fn fill-shirt [{: club : candidates &as team} shirt fits?]
  "Give a shirt to the best available player for whom `fits?` is true."
  (var (?best ?rating) nil)
  (each [_ number (ipairs candidates)]
    (when (and (allowed-at? team number (. club.places shirt)) (fits? number))
      (let [rating (rate-at team number shirt)]
        (when (or (not ?rating) (< ?rating rating))
          (set (?best ?rating) (values number rating))))))
  (set (. club.shirts shirt) ?best))

(fn find-exchange [{: club : candidates &as team} first last leaves? comes?]
  "Among the shirts from `first` to `last` whose wearer has to leave, the one where someone without
a shirt replaces him best, and that player. If there is nobody, the last such shirt alone."
  (var (?shirt ?coming ?gain) nil)
  (for [shirt first last]
    (let [?leaving (. club.shirts shirt)]
      (when (and ?leaving (leaves? ?leaving))
        (when (not ?coming) (set ?shirt shirt))
        (let [now (rate-at team ?leaving shirt)]
          (each [_ number (ipairs candidates)]
            (when (and (allowed-at? team number (. club.places shirt)) (comes? number)
                       (not (wears-shirt? team number)))
              (let [gain (- (rate-at team number shirt) now)]
                (when (or (not ?gain) (< ?gain gain))
                  (set (?shirt ?coming ?gain) (values shirt number gain))))))))))
  (values ?shirt ?coming))

(fn count-team [{: club} counts?]
  "How many of the first eleven shirts have a wearer for whom `counts?` is true."
  (faccumulate [count 0 shirt 1 team-size]
    (let [?number (. club.shirts shirt)]
      (if (and ?number (counts? ?number)) (+ count 1) count))))

(fn anyone [] "For whoever will do." true)

(fn give-one-shirt-each [{: club &as team}]
  "Who is the best for several shirts keeps the one where the others would do worst."
  (for [shirt 1 team-size]
    (let [?number (. club.shirts shirt)]
      (when ?number
        (let [same? (fn [other] (= other ?number))]
          (for [_ 2 (count-team team same?)]
            (let [(given-up ?coming) (find-exchange team 1 team-size same? anyone)]
              (set (. club.shirts given-up) ?coming))))))))

(fn find-worst [{: club &as team} counts?]
  "The shirt of the first eleven whose wearer suits his place worst, of those that count; or nil."
  (var (?worst ?lowest) nil)
  (for [shirt 1 team-size]
    (let [?number (. club.shirts shirt)]
      (when (and ?number (counts? shirt))
        (let [rating (rate-at team ?number shirt)]
          (when (or (not ?lowest) (< rating ?lowest))
            (set (?worst ?lowest) (values shirt rating)))))))
  ?worst)

(fn limit-substitutions [{: club : competition : live-match : side &as team}]
  "Take back those who would come on if there are not so many substitutions left."
  (let [on-bench? (fn [number] (= :bench (. (get-entry team number) :status)))
        plays? (fn [number] (on-pitch? (get-entry team number)))
        used (. live-match (. use-counters side))
        wanted (+ used (count-team team on-bench?))]
    (for [_ (+ competition.most-substitutions 1) wanted]
      (let [(shirt ?staying) (find-exchange team 1 team-size on-bench? plays?)]
        (set (. club.shirts shirt) ?staying)))))

(fn keep-substitutes [{: club : squad : players &as team}]
  "Whoever has come on stays on: he gets the shirt where he does best against its wearer."
  (let [came-on? (fn [number] (= :came-on (. (get-entry team number) :status)))]
    (each [_ number (ipairs squad)]
      (when (and (not= 0 (. players number :match-shirt)) (not (wears-shirt? team number))
                 (came-on? number))
        (var (?shirt ?gain) nil)
        (for [shirt 1 team-size]
          (let [?wearer (. club.shirts shirt)]
            (when (and ?wearer (not (came-on? ?wearer)))
              (let [gain (- (rate-at team number shirt) (rate-at team ?wearer shirt))]
                (when (or (not ?gain) (< ?gain gain)) (set (?shirt ?gain) (values shirt gain)))))))
        (when ?shirt (set (. club.shirts ?shirt) number))))))

(fn leave-out-sent-off [{: club : live-match : side &as team}]
  "Play with one fewer for each red card, but never without a goalkeeper."
  (let [allowed (- team-size (. live-match (. lost-counters side)))]
    (for [_ (+ allowed 1) (count-team team anyone)]
      (let [?shirt (find-worst team (fn [shirt] (not= goal-place (. club.places shirt))))]
        (when ?shirt (set (. club.shirts ?shirt) nil))))))

(fn put-someone-in-goal [{: club &as team}]
  "If nobody is in goal, whoever is missed least goes there."
  (when (not (. club.shirts 1))
    (let [?shirt (find-worst team anyone)]
      (when ?shirt
        (let [number (. club.shirts ?shirt)]
          (set (. club.shirts ?shirt) nil)
          (set (. club.shirts 1) number))))))

(fn limit-foreigners [{: game : club : number : competition : last-shirt &as team}]
  "Exchange foreigners until there are no more than the competition allows, on the bench first."
  (let [from-abroad? (fn [player] (foreign? game (. game.players player) number))
        from-here? (fn [player] (not (from-abroad? player)))
        count (faccumulate [count 0 shirt 1 last-shirt]
                (let [?player (. club.shirts shirt)]
                  (if (and ?player (from-abroad? ?player)) (+ count 1) count)))]
    (for [_ (+ competition.foreigners 1) count]
      (let [(on-bench ?coming) (find-exchange team first-on-bench last-shirt from-abroad?
                                              from-here?)]
        (if ?coming (set (. club.shirts on-bench) ?coming)
            (let [(?shirt ?other) (find-exchange team 1 team-size from-abroad? from-here?)]
              (set (. club.shirts (or ?shirt on-bench)) ?other)))))))

(fn choose-players [{: club : occasion : in-match? &as team} formation ?with-bench]
  "Fill a formation, and with `?with-bench` also the bench."
  (lineups.empty-shirts club)
  (lineups.use-formation {: club} formation)
  (for [shirt 1 team-size] (fill-shirt team shirt anyone))
  (give-one-shirt-each team)
  (when occasion.plays?
    (if in-match?
        (do (limit-substitutions team)
            (keep-substitutes team)
            (leave-out-sent-off team)
            (put-someone-in-goal team))
        (do (when ?with-bench
              (for [shirt first-on-bench team.last-shirt]
                (fill-shirt team shirt (fn [number] (not (wears-shirt? team number))))))
            (limit-foreigners team)))))

(fn weigh [place worth]
  "How much a place counts for a team, by what each kind of play is worth to it."
  (if (= place goal-place) goal-weight
      (accumulate [sum 0 i share (ipairs (. line-shares (math.ceil (/ place line-width))))]
        (+ sum (* share (. worth i))))))

(fn rate-team [{: club &as team} worth]
  "How good the first eleven are together."
  (faccumulate [sum 0 shirt 1 team-size]
    (let [?number (. club.shirts shirt)]
      (if ?number (+ sum (* (rate-at team ?number shirt) (weigh (. club.places shirt) worth)))
          sum))))

(fn considers? [club wish formation usual]
  "Does the manager think of this formation at all?"
  (or (= formation usual)
      (and (<= wish.first formation wish.last)
           (or (= formation 1) (<= usual-formations.first formation usual-formations.last)
               (= (% club.whim habit-kinds) (% (- formation 1) habit-kinds))))))

(fn find-best-formation [{: club &as team} wish usual]
  "The number of the formation with the best team, the first one of equals."
  (var (?best ?highest) nil)
  (each [formation (ipairs formations)]
    (when (considers? club wish formation usual)
      (choose-players team formation)
      (let [rating (rate-team team wish.worth)
            value (if (= formation usual) (cut (/ (* rating wish.habit) 100)) rating)]
        (when (or (not ?highest) (< ?highest value))
          (set (?best ?highest) (values formation value))))))
  ?best)

(fn get-habits [{: managers} {: manager : formation : style}]
  "The formation that the team mostly plays in, by number, and its style."
  (let [habits (if manager (. managers manager) {: formation : style})]
    (values (+ habits.formation 1)
            (if (<= first-style habits.style last-style) habits.style first-style))))

(fn choose [game live-match {: number : side : wish : in-match? : draw}]
  "Choose the team of a club for its next match, or change it during the match. `draw` gives a
random number from 0 to below the one that it gets."
  (let [club (. game.clubs number)
        competition (. game.competitions live-match.competition)
        occasion (make-occasion game live-match number side)
        squad (fcollect [i 1 club.squad-size] (. club.squad i))
        team {: game : club : number : side : in-match? : live-match : competition : occasion
              :players game.players
              :entries occasion.entries
              : squad
              :candidates (icollect [_ i (ipairs squad)]
                            (when (available? game.players occasion.entries in-match? i) i))
              :last-shirt (+ team-size competition.substitutes)
              :raters (make-raters occasion squad in-match?)}
        (usual style) (get-habits game club)]
    (set club.current-style style)
    (choose-players team (find-best-formation team (. wishes wish) usual) true)
    (when occasion.plays?
      (let [lineup (lineups.make-lineup club competition occasion.entries)]
        (set-pieces.choose-captain game number lineup draw)
        (set-pieces.choose-takers game number lineup draw)))))

{: choose}
