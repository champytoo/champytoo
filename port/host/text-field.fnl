;; text-field.fnl -- Is the player typing, and what was the last letter?
;;
;; One routine of the original takes all typed text. It asks for keys in a loop of its own.

(local unicorn (require :host.unicorn))
(local memory (require :host.memory))
(local layout (require :host.layout))

(local asks-at 0x14AA7)              ; where it asks for the next key
(local size-at 0x50)                 ; from `esp`; the text is at `esp` itself

(fn note-asking [machine]
  "The next request for input comes from the text field; remember its last character, 0 if none."
  (let [stack (unicorn.get machine.cpu :esp)
        size (. machine.memory.bytes (+ stack size-at))]
    (set machine.typed (if (= size 0) 0 (. machine.memory.bytes (+ stack size -1))))))

(fn report [machine]
  "Tell the window whether the request for input that is being answered came from the text field."
  (memory.write-u32 machine.memory layout.typed (if machine.typed (+ machine.typed 1) 0))
  (set machine.typed nil))

(fn get-last-character [guest]
  "The code of the last typed character, 0 if there is none yet, or nil if nothing is being typed."
  (let [typed (memory.read-u32 guest layout.typed)]
    (when (< 0 typed) (- typed 1))))

{: asks-at : note-asking : report : get-last-character}
