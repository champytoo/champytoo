;; messages.fnl -- Show the original's own pages with a message or for typing, while they are there.

(local layout (require :host.layout))
(local memory (require :host.memory))
(local text (require :io.text))

(local message-page 0x7972C)      ; in the colors of a team
(local places {:title layout.message :words (+ layout.message 0x100)})
(local typing-page 0x1482C)
(local no-text 0xED788)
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

(fn type-words [machine title prompt most-letters]
  "Let the player type a text of up to `most-letters`, and return it."
  (each [name value (pairs {: title :words prompt})]
    (memory.write-string machine.memory (. places name) (.. (text.encode value) "\0")))
  (text.decode (memory.read-text machine.memory
                                 (machine:call typing-page {:eax places.title :edx places.words
                                                            :ebx most-letters :ecx 0}
                                               (+ no-text layout.slide)))))

{: show : ask : type-words}
