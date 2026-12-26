;; keyboard.fnl -- Which keys reach the original, and as what.
;;
;; Its text fields take arrow keys for letters, `*` ends the game at once without saving, and `&`
;; writes a picture of the screen to the game's folder. None of those are sent.

(local codes {:return 0x1C0D :kpenter 0x1C0D :escape 0x011B :backspace 0x0E08})
(local harmful {"*" true "&" true})

(fn key->code [key]
  "The BIOS code of a key that is not a character, or nil if the original has no use for it."
  (. codes key))

(fn text->code [text]
  "The code of a typed character, or nil for one the original cannot take."
  (when (and (= 1 (length text)) (text:find "^[ -~]$") (not (. harmful text)))
    (text:byte)))

{: key->code : text->code}
