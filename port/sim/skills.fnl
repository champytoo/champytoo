;; skills.fnl -- What a player can do at his age, in numbers from 1 to 20.
;;
;; Each has a number for each skill in the database. The young do not reach all of them yet, and
;; the old no longer: age sets a limit, a year or two earlier for some than for others.

(local least 1)
(local most 20)
(local spread 5)                 ; players differ by as many years, half of them below 0
(local grown-up 25)

;; In the order of the page that asks for them. The limits: `:experience` comes with the years;
;; `:body` grows and wanes; `:speed` only wanes.
(local skills [{:name :adaptability :limit :experience} {:name :aggression} {:name :creativity}
               {:name :determination} {:name :dribbling} {:name :flair} {:name :heading}
               {:name :influence :limit :experience} {:name :injury-proneness}
               {:name :off-the-ball} {:name :pace :limit :speed} {:name :passing}
               {:name :positioning} {:name :set-pieces} {:name :shooting}
               {:name :stamina :limit :body} {:name :strength :limit :body} {:name :tackling}
               {:name :technique}])

(local first-age 15)             ; of the lists; before it the limit is the lowest
(local by-experience [1 3 6 9 12 15 18])
(local by-body [1 4 8 12 16 20 20 20 20 20 20 20 20 20 18 16 14 13 12 11 9 6 3 2 1])

(fn get-limit [kind age early-years]
  "The highest number that a kind of limit allows. A player ages `early-years` before others."
  (let [place (- (+ age early-years) first-age -1)
        (limits after) (if (= kind :experience) (values by-experience most)
                           (values by-body least))]
    (if (and (= kind :speed) (< age grown-up)) most
        (< place 1) least
        (or (. limits place) after))))

(fn limit-by-age [player age kind]
  "The highest number that a player can have now in what a kind of limit is for."
  (get-limit kind age (- (% player.aging spread) (math.floor (/ spread 2)))))

(fn measure [player age {: name :limit ?limit}]
  "What the player has of a skill now."
  (let [full (. player name)]
    (if ?limit (math.min full (limit-by-age player age ?limit)) full)))

{: least : most : skills : limit-by-age : measure}
