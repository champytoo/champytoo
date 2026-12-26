;; positions.fnl -- Where on the pitch a player plays best.
;;
;; For each place and side a player has a number: 0 if he cannot play there, 1 if he can, and 2 if
;; it is his own.

(local at-home 2)

(fn own? [value]
  "Is it a place or side of his own?"
  (= value at-home))

(fn sweeper? [{: sweeper : central}]
  "Is he at home behind the defense?"
  (and (own? sweeper) (own? central)))

(fn striker? [{: attacker : support : left-sided : right-sided : central}]
  "Does he play in the middle of the attack, and nowhere else in it?"
  (and (own? attacker) (< support at-home) (= 0 (+ left-sided right-sided)) (own? central)))

(fn forward? [{: attacker : support : midfielder}]
  "Does he play in the attack in any other way?"
  (and (or (own? support) (own? attacker)) (or (< midfielder at-home) (own? attacker))))

(fn get-midfield-place [{: anchor : midfielder : support : defender}]
  "Which place in midfield is his, or nil."
  (if (and (own? anchor) (< defender at-home)) :defensive
      (and (own? midfielder) (own? support) (< anchor at-home)) :attacking
      (own? midfielder) :middle))

(fn describe [player]
  "All in a few letters, such as `GK`, `D/DM C` or `S C`."
  (let [places []
        add (fn [text] (table.insert places text))]
    (when (sweeper? player) (add :SW))
    (when (own? player.defender) (add :D))
    (case (get-midfield-place player) :defensive (add :DM) :attacking (add :AM) :middle (add :M))
    (if (striker? player) (add :S) (forward? player) (add :F))
    (let [sides (table.concat (icollect [_ [side letter] (ipairs [[player.right-sided :R]
                                                                  [player.left-sided :L]
                                                                  [player.central :C]])]
                                (when (own? side) letter)))]
      (if (own? player.goalkeeper) :GK
          (.. (table.concat places "/") " " sides)))))

(fn rank [player]
  "How far back he plays, to list a team from the goalkeeper to the strikers."
  (let [middle (case (get-midfield-place player) :defensive 20 :attacking 10 :middle 15)
        front (if (striker? player) 1 (forward? player) 5)
        back (if (own? player.defender) 25 (sweeper? player) 30)
        side (if (own? player.right-sided) 2 (own? player.left-sided) 1 0)]
    (if (own? player.goalkeeper) 35
        (+ side (or front middle back 0)))))

{: describe : rank}
