;; names.fnl -- How the names of people are written where there is little room.

(fn describe [{: first-name : second-name}]
  "The whole name."
  (if (= first-name "") second-name (.. first-name " " second-name)))

(fn get-first-letter [text]
  "The first letter, which can have two bytes."
  (text:match "^[^\x80-\xBF][\x80-\xBF]*"))

(fn shorten [{: first-name : second-name}]
  "The second name, and one letter of the first."
  (if (= first-name "") second-name
      (.. second-name " " (get-first-letter first-name))))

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

(fn capitalize [text]
  "The text in capitals, with or without accents."
  (let [raise (fn [letter] (string.char 0xC3 (- (letter:byte 2) 0x20)))]
    (pick-values 1 (: (text:upper) :gsub "\xC3[\xA0-\xBD]" raise))))

(fn starts-with? [text start]
  "Does a text begin like this? Capitals do not matter."
  (= (capitalize start) (: (capitalize text) :sub 1 (length (capitalize start)))))

(fn list-forms [{: first-name : second-name &as person}]
  "The ways to write a name."
  (let [forms [second-name (describe person) (shorten person) (.. second-name "," first-name)]]
    (when (not= first-name "")
      (table.insert forms (.. (get-first-letter first-name) "." second-name)))
    forms))

{: describe : shorten : describe-wearer : join : starts-with? : list-forms}
