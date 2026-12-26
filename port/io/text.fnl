;; text.fnl -- The game's texts, one byte for each character, as UTF-8 and back.
;;
;; The bytes are taken as the first 256 characters of Unicode, which have one or two bytes in UTF-8.

(fn widen [character]
  "The two bytes of a character past the first 128."
  (let [code (character:byte)]
    (string.char (+ 0xC0 (bit.rshift code 6)) (+ 0x80 (bit.band code 63)))))

(fn narrow [character]
  "The one byte of such a character."
  (let [(high low) (character:byte 1 2)]
    (string.char (+ (* 64 (- high 0xC0)) (- low 0x80)))))

(fn decode [text]
  "A text of the game as UTF-8."
  (pick-values 1 (text:gsub "[\x80-\xFF]" widen)))

(fn encode [text]
  "A UTF-8 text as the game stores it. Raises if the game has no such character."
  (assert (not (text:find "[\xC4-\xFF]")) (.. "the game has no letters for " text))
  (pick-values 1 (text:gsub "[\xC2\xC3][\x80-\xBF]" narrow)))

{: decode : encode}
