;; letters.fnl -- Choosing letters one after another, for typing without a keyboard.

(local alphabet "abcdefghijklmnopqrstuvwxyz '-.0123456789")
(local space 32)

(fn get-next [code step capital?]
  "The code of the letter `step` places after the one with this code; 0 stands for no letter yet."
  (let [?place (when (< 0 code) (alphabet:find (string.lower (string.char code)) 1 true))
        place (if ?place (+ ?place step) (< 0 step) 1 (length alphabet))
        at (+ 1 (% (- place 1) (length alphabet)))
        letter (alphabet:sub at at)]
    (string.byte (if capital? (letter:upper) letter))))

(fn starts-word? [code]
  "Does a word start after the character with this code?"
  (or (= code 0) (= code space)))

(fn get-case [code]
  "Is this letter a capital? Returns nil for what has no capitals."
  (let [character (string.char code)]
    (when (character:find "%a") (= character (character:upper)))))

{: get-next : starts-word? : get-case}
