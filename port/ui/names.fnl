;; names.fnl -- How the names of people are written where there is little room.

(fn describe [{: first-name : second-name}]
  "The whole name."
  (if (= first-name "") second-name (.. first-name " " second-name)))

(fn shorten [{: first-name : second-name}]
  "The second name, and one letter of the first."
  (if (= first-name "") second-name
      (.. second-name " " (first-name:match "^[^\x80-\xBF][\x80-\xBF]*"))))

(fn shared? [club shirt-count players name]
  "Do two of those with a shirt have the same second name?"
  (< 1 (faccumulate [count 0 shirt 1 shirt-count]
         (let [?player (. club.shirts shirt)]
           (if (and ?player (= name (. players ?player :second-name))) (+ count 1) count)))))

(fn describe-wearer [{: club : shirt-count} players shirt]
  "The second name of whoever wears a shirt, or the whole one if someone else has the same."
  (let [player (. players (. club.shirts shirt))]
    (if (shared? club shirt-count players player.second-name) (describe player)
        player.second-name)))

(fn join [names]
  "Several names as `A, B and C`."
  (let [count (length names)]
    (if (< count 2) (or (. names 1) "")
        (.. (table.concat names ", " 1 (- count 1)) " and " (. names count)))))

{: describe : shorten : describe-wearer : join}
