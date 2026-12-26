;; capitals.fnl -- The original's way of writing a text in capitals, which it compares names by.

(local memory (require :host.memory))

(fn read-capitals [guest address]
  "The text at `address` in the original's capitals: a to z, and the accented letters E0 to FD."
  (let [text (string.upper (memory.read-text guest address))]
    (if (text:find "[\xE0-\xFD]")
        (text:gsub "[\xE0-\xFD]" (fn [letter] (string.char (- (letter:byte) 0x20))))
        text)))

{: read-capitals}
