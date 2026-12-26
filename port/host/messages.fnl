;; messages.fnl -- Show the original's own page with a message, as long as it is there.

(local layout (require :host.layout))
(local memory (require :host.memory))
(local text (require :io.text))

(local message-page 0x7972C)      ; in the colors of a team
(local places {:title layout.message :words (+ layout.message 0x100)})
(local only-done 1)
(local yes-or-no 2)

(fn open [machine team title words buttons]
  "Show a message with these buttons. Returns what was clicked."
  (each [name value (pairs {: title : words})]
    (memory.write-string machine.memory (. places name) (.. (text.encode value) "\0")))
  (bit.band 0xFF (machine:call message-page {:eax (- team 1) :edx places.title :ebx places.words
                                             :ecx buttons})))

(fn show [machine team title words]
  "Show a message until the player has read it."
  (open machine team title words only-done))

(fn ask [machine team title words]
  "Ask a question; true for yes."
  (not= 0 (open machine team title words yes-or-no)))

{: show : ask}
