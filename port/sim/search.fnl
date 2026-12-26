;; search.fnl -- Which players a search finds, and in which order.
;;
;; The criteria of a search are a table with a keyword for each of the `questions`; `:skills`, with
;; the `:least` and the `:most` of each; and `:usual-place`, what `:place` is when all is reset.
;; Players and teams go by their numbers. What the simulation knows better are functions of
;; `answers`, which `host/search-bridge.fnl` describes.

(local skills (require :sim.skills))
(local sorting (require :sim.sorting))
(local teams (require :sim.teams))

;; What can be asked, and the answers in the order of the clicks; the first one is the usual one.
(local questions
       [{:name :status :options [:any :for-sale :for-loan :free :out-of-contract :last-season]}
        {:name :position :options [:any :goalkeepers :defenders :midfielders :attackers]}
        {:name :side :options [:any :central :right :left]}
        {:name :age :options [:any :15-19 :15-24 :20-29 :25-29 :30+]}
        {:name :value :options [:any :free :25k :50k :100k :250k :500k :1m :2m :5m]}
        {:name :place :options [:domestic :european-union :abroad :interested-abroad
                               :home-players-abroad :anywhere :home-players :league-scout-1
                               :league-scout-2 :league-scout-3 :european-scout :world-scout]}
        {:name :availability :options [:any :available]}
        {:name :injuries :options [:any :fit]}
        {:name :order :options [:value :rating :form :goals :assists :caps]}
        {:name :words :options [:any :typed]}])

(local scouts {:league-scout-1 1 :league-scout-2 2 :league-scout-3 3 :european-scout 4
               :world-scout 5})
(local ages {:any [0 200] :15-19 [15 19] :15-24 [15 24] :20-29 [20 29] :25-29 [25 29]
             :30+ [30 200]})
(local wrong-ages {:any [0 200] :15-19 [15 21] :15-24 [19 25] :20-29 [20 30] :25-29 [25 32]
                   :30+ [30 200]})
(local highest-values {:any math.huge :free 0 :25k 25000 :50k 50000 :100k 100000 :250k 250000
                       :500k 500000 :1m 1000000 :2m 2000000 :5m 5000000})
(local at-home 2)                ; of a position: that it is his own
(local fewest-games 3)           ; for an average rating: one of so many matches of his club

(fn get-home [game team]
  "The country of a team, which can be a national team itself."
  (if (teams.national? game team) team (. game.clubs team :nation)))

(fn get-base [game {: club : nation}]
  "The country where a player plays. One without a club is where he is from."
  (if (. game.stand-ins club) nation (. game.clubs club :nation)))

(fn get-region [game nation]
  "The part of the world that a country belongs to."
  (?. game.clubs nation :region))

(fn reset-skills []
  "Any player will do."
  (collect [_ {: name} (ipairs skills.skills)]
    (values name {:least skills.least :most skills.most})))

(fn reset [usual-place]
  "The criteria before anything is chosen."
  (let [criteria (collect [_ {: name : options} (ipairs questions)] (values name (. options 1)))]
    (set criteria.place usual-place)
    (set criteria.usual-place usual-place)
    (set criteria.skills (reset-skills))
    criteria))

(fn get-usual-place [game team shortlist?]
  "Where a search begins to look: a club at home, a national team among its own."
  (if (teams.national? game team) :home-players shortlist? :anywhere :domestic))

(fn turn [criteria name step]
  "Go on to the next answer to a question, or back with a step of -1."
  (let [{: options} (accumulate [?found nil _ question (ipairs questions)]
                     (if (= question.name name) question ?found))
        now (accumulate [?found nil i option (ipairs options)]
              (if (= option (. criteria name)) i ?found))]
    (set (. criteria name) (. options (+ 1 (% (+ now step -1) (length options)))))))

(fn usual? [criteria name]
  "Is the answer to a question the one before anything is chosen?"
  (= (. criteria name) (. (reset criteria.usual-place) name)))

(fn has-status? [{: transfer-status : contract-over : contract-ends} wanted season]
  "Can he be had in this way? The numbers are the original's."
  (case wanted
    :any true
    :for-sale (or (= transfer-status 1) (= transfer-status 2))
    :for-loan (= transfer-status 3)
    :free (= transfer-status 4)
    :out-of-contract (and contract-over (not= transfer-status 4))
    :last-season (or contract-over (= (+ 1900 contract-ends.year) (+ season 1)))))

(fn has-position? [{: goalkeeper : sweeper : defender : anchor : midfielder : support : attacker}
                   wanted]
  "Is this his own part of the pitch?"
  (case wanted
    :any true
    :goalkeepers (<= at-home goalkeeper)
    :defenders (or (<= at-home sweeper) (<= at-home defender))
    :midfielders (or (<= at-home midfielder) (<= at-home anchor))
    :attackers (and (<= midfielder attacker) (or (<= at-home support) (<= at-home attacker)))))

(fn has-side? [{: central : right-sided : left-sided} wanted]
  "Is this his own side?"
  (<= at-home (case wanted :any at-home :central central :right right-sided :left left-sided)))

(fn from-place? [game team number place answers]
  "Is he where the team looks for players, or what they are looked for as?"
  (let [player (. game.players number)
        home (get-home game team)
        base (get-base game player)
        national? (teams.national? game team)
        region (get-region game home)]
    (case place
      :domestic (= base home)
      :european-union (. game.clubs player.nation :in-european-union)
      :abroad (not= base home)
      :interested-abroad (and (not= base home)
                              (or national? (answers.would-come? team number)))
      :home-players-abroad (and (not= region (get-region game base))
                                (= region (get-region game player.nation)))
      :anywhere true
      :home-players (= player.nation home)
      _ (and (not national?) (not= nil (answers.recommend team (. scouts place) number))))))

(fn has-skills? [player age wanted]
  "Is each of his skills between the least and the most that is wanted?"
  (accumulate [so-far? true _ skill (ipairs skills.skills) &until (not so-far?)]
    (let [{: least : most} (. wanted skill.name)
          level (skills.measure player age skill)]
      (and (<= least (math.max skills.least level)) (<= level most)))))

(fn fits? [game {: team : criteria : words : named? : keep-bug?} number answers]
  "Is a player what the search is for?"
  (let [player (. game.players number)
        age (answers.get-age player)
        [youngest oldest] (. (if keep-bug? wrong-ages ages) criteria.age)]
    (and (has-status? player criteria.status game.season)
         (has-position? player criteria.position)
         (has-side? player criteria.side)
         (<= youngest age oldest)
         (<= (answers.estimate-value team number) (. highest-values criteria.value))
         (from-place? game team number criteria.place answers)
         (or (= criteria.availability :any) (answers.available? team number))
         (or (= criteria.injuries :any) (= 0 player.days-injured))
         (or (= criteria.words :any) (named? game player words))
         (has-skills? player age criteria.skills))))

(fn sum-season [player]
  "What he did for his club this season, in the league and the cups: `:games`, `:goals`, `:assists`
and the average `:rating` in hundredths, nil without a game."
  (let [games (+ player.league-games player.cup-games)]
    {: games
     :goals (+ player.league-goals player.cup-goals)
     :assists (+ player.league-assists player.cup-assists)
     :rating (when (< 0 games)
               (math.floor (/ (* 100 (+ player.league-rating-sum player.cup-rating-sum))
                              games)))}))

(fn measure-rating [game player]
  "His average rating, or 0 if he played too seldom."
  (let [{: games : rating} (sum-season player)
        needed (math.floor (/ (. game.clubs player.club :matches-played) fewest-games))]
    (if (and rating (<= needed games)) rating 0)))

(fn measure [game team number order answers]
  "The number by which the list is sorted."
  (let [player (. game.players number)]
    (case order
      :value (answers.estimate-value team number)
      :rating (measure-rating game player)
      :form player.form
      :caps player.caps
      _ (. (sum-season player) order))))

(fn find [game {: team : shortlist? : words : criteria &as search} answers]
  "The numbers of the players that a search finds, the best first. `search` has the `:team` that
looks; whether it looks only on its `:shortlist?`; the `:criteria`; the `:words` that a name has to
fit; the function `:named?` that decides it; and `:keep-bug?`, for the ages that the original looks
for. A team finds its own players only by words, or once it has looked for some."
  (let [listed (collect [_ number (pairs (. game.clubs team :shortlist))] (values number true))
        found []]
    (for [number 1 game.player-count]
      (when (and (or (not= team (. game.players number :club)) (not= words ""))
                 (or (not shortlist?) (. listed number))
                 (fits? game search number answers))
        (table.insert found {: number})))
    (each [_ item (ipairs found)]
      (set item.measure (measure game team item.number criteria.order answers)))
    (icollect [_ {: number} (ipairs (sorting.sort-by-swapping
                                      found (fn [one other] (< other.measure one.measure))))]
      number)))

{: questions
 : scouts
 : get-home
 : get-base
 : get-usual-place
 : reset
 : reset-skills
 : usual?
 : turn
 : sum-season
 : find}
