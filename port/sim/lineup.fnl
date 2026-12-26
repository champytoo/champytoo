;; lineup.fnl -- Who plays where: a team's shirts, their places on the pitch, and set pieces.
;;
;; A lineup is `{:club :shirt-count :entries}`. `:entries` is nil but during a match, when it has
;; for each shirt what its wearer did so far. The places are explained in `formations.fnl`.

(local formations (require :sim.formations))

(local lineup-size 11)
(local most-shirts 16)
(local goal-place 0)
(local usual-taker 9)              ; of penalties
(local usual-corner-taker 11)
(local usual-free-kick-taker 8)

(fn make-lineup [club competition entries]
  "The lineup of a club for the match in `competition`, if it has one today."
  {: club
   :shirt-count (if (= club.match-phase :none) most-shirts
                    (+ lineup-size competition.substitutes))
   :entries (when (= club.match-phase :during) entries)})

(fn plays? [{: club : entries} shirt]
  "Is the wearer of this shirt in the team, or during a match still on the pitch?"
  (and (not= nil (. club.shirts shirt))
       (if entries
           (let [{: status} (. entries shirt)] (or (= status :playing) (= status :came-on)))
           (<= shirt lineup-size))))

(fn find-player [lineup fits?]
  "The first shirt of a player who plays and for whom `fits?` is true, or nil."
  (faccumulate [?found nil shirt 1 lineup.shirt-count &until ?found]
    (when (and (plays? lineup shirt) (fits? shirt)) shirt)))

(fn someone-at? [{: club &as lineup} place]
  "Does anyone play at this place?"
  (not= nil (find-player lineup (fn [shirt] (= place (. club.places shirt))))))

(fn uses-place? [{: places} place]
  "Does the formation have a player at this place?"
  (faccumulate [found? false i 1 lineup-size &until found?] (= place (. places i))))

(fn find-formation [{: club &as lineup}]
  "The number of the formation that the team plays in, or nil if it is one of its own."
  (accumulate [?found nil number formation (ipairs formations) &until ?found]
    (when (not (find-player lineup (fn [shirt]
                                     (not (uses-place? formation (. club.places shirt))))))
      number)))

(fn swap [list one other]
  "Exchange two values of a list."
  (let [kept (. list one)]
    (set (. list one) (. list other))
    (set (. list other) kept)))

(fn swap-places [club shirt other]
  "Let two players exchange their places, and where they run to."
  (swap club.places shirt other)
  (swap club.runs shirt other))

(fn fill-places [lineup]
  "Give the places of those of the first eleven who are off the pitch to those who came on."
  (var next-shirt (+ lineup-size 1))
  (for [shirt 1 lineup-size]
    (when (not (plays? lineup shirt))
      (while (and (<= next-shirt lineup.shirt-count) (not (plays? lineup next-shirt)))
        (set next-shirt (+ next-shirt 1)))
      (when (<= next-shirt lineup.shirt-count) (swap-places lineup.club shirt next-shirt))
      (set next-shirt (+ next-shirt 1)))))

(fn put-goalkeeper-in-goal [{: club &as lineup} players]
  "If someone else is in goal, exchange him with the first who can keep it."
  (let [keeper? (fn [shirt] (< 0 (. players (. club.shirts shirt) :goalkeeper)))
        ?in-goal (find-player lineup (fn [shirt] (= goal-place (. club.places shirt))))
        ?keeper (find-player lineup keeper?)]
    (when (and ?in-goal ?keeper (not (keeper? ?in-goal))
               (not= goal-place (. club.places ?keeper)))
      (swap-places club ?in-goal ?keeper))))

(fn use-formation [{: club : entries &as lineup} number players]
  "Let the team play in a formation. During a match those who play get its places."
  (let [{: places : runs} (. formations number)]
    (for [shirt 1 most-shirts]
      (set (. club.places shirt) (. places shirt))
      (set (. club.runs shirt) (. runs shirt)))
    (set club.current-formation (- number 1))
    (when entries
      (fill-places lineup)
      (put-goalkeeper-in-goal lineup players))))

(fn empty-shirts [club]
  "Take back all shirts, and who was captain."
  (for [shirt 1 most-shirts] (set (. club.shirts shirt) nil))
  (set club.captain 1)
  (set club.captain-chosen false))

(fn move-player [{: club &as lineup} shirt place]
  "Put a player at another place. Whoever has it already gets his."
  (when (not= place (. club.places shirt))
    (let [?other (faccumulate [?found nil i 1 most-shirts &until ?found]
                   (when (= place (. club.places i)) i))]
      (if (not ?other) (set (. club.places shirt) place)
          (swap club.places shirt ?other))
      (if (and ?other (<= ?other lineup.shirt-count) (plays? lineup ?other))
          (swap club.runs shirt ?other)
          (set (. club.runs shirt) place)))))

(fn shirt? [number]
  "Is it the number of a shirt?"
  (<= 1 number most-shirts))

(fn name-takers [club shootout?]
  "Fill in who takes set pieces where nobody is named, and for a shootout the next four too."
  (when (not (shirt? club.penalties)) (set club.penalties usual-taker))
  (when shootout?
    (each [i shirt (ipairs club.next-penalties)]
      (when (not (shirt? shirt))
        (set (. club.next-penalties i)
             (if (= club.penalties (+ i 1)) usual-corner-taker (+ i 1))))))
  (when (not (shirt? club.corners)) (set club.corners usual-corner-taker))
  (when (not (shirt? club.free-kicks)) (set club.free-kicks usual-free-kick-taker)))

(fn list-penalty-takers [club shootout?]
  "The shirts of those who take penalties, in order: one, or five for a shootout."
  (let [takers [club.penalties]]
    (when shootout? (each [_ shirt (ipairs club.next-penalties)] (table.insert takers shirt)))
    takers))

(fn change-penalty-taker [club shirt other shootout?]
  "Let another player take the penalty of this one; if he has one himself they exchange them."
  (let [takers (list-penalty-takers club shootout?)
        find (fn [wanted]
               (faccumulate [?found nil i 1 (length takers) &until ?found]
                 (when (= wanted (. takers i)) i)))
        (?first ?second) (values (find shirt) (find other))]
    (when ?first (set (. takers ?first) other))
    (when ?second (set (. takers ?second) shirt))
    (set club.penalties (. takers 1))
    (for [i 2 (length takers)] (set (. club.next-penalties (- i 1)) (. takers i)))))

{: make-lineup
 : plays?
 : someone-at?
 : find-formation
 : use-formation
 : empty-shirts
 : swap-places
 : move-player
 : name-takers
 : list-penalty-takers
 : change-penalty-taker}
