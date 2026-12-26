;; teams.fnl -- What kind of team a team is. National teams are teams too.
;;
;; A game has `:clubs`, all teams, which go by their place in that list; `:managers`; `:humans`,
;; the people who play, by the number that their manager has; `:leagues`, for each country that is
;; played its `:nations` and `:divisions`; and `:stand-ins`, the numbers of clubs that are no real
;; ones, such as `Free Transfer`.

(local continents {:africa true :asia true :north-america true :europe true :oceania true
                   :south-america true :defunct true})

(fn real? [game number]
  "Is it a team that exists? Others are kept for the history of players."
  (and (not (. game.stand-ins number))
       (not= :defunct (. game.clubs number :nation))))

(fn national? [game number]
  "Is it a national team, of any age?"
  (let [{: nation : under-21-team} (. game.clubs number)]
    (or under-21-team (= true (. continents nation)))))

(fn get-human [game number]
  "The person who manages the team, or nil."
  (let [?manager (. game.managers (. game.clubs number :manager))]
    (. game.humans (?. ?manager :human))))

(fn led-by-human? [game number]
  "Does a person manage the team who is not on holiday?"
  (let [?human (get-human game number)]
    (and (not= nil ?human) (not ?human.on-holiday))))

(fn has? [list wanted]
  "Is it in the list?"
  (accumulate [found? false _ value (ipairs list)]
    (or found? (= value wanted))))

(fn played? [game number]
  "Is it in a division that is played match by match, or the national team of such a country?"
  (let [{: division} (. game.clubs number)]
    (accumulate [found? false _ {: nations : divisions} (ipairs game.leagues)]
      (or found? (has? nations number) (has? divisions division)))))

(fn find-under-21 [game number]
  "The number of a country's team of players under 21, or nil."
  (when (national? game number)
    (let [wanted (.. (. game.clubs number :english-long-name) " U21")]
      (accumulate [?found nil i club (ipairs game.clubs) &until ?found]
        (when (= club.english-long-name wanted) i)))))

(fn get-continent [game number]
  "The continent of a club's country, or nil for one without a country."
  (let [{: nation} (. game.clubs number)]
    (?. game.clubs nation :nation)))

{: real?
 : national?
 : get-human
 : led-by-human?
 : played?
 : find-under-21
 : get-continent}
