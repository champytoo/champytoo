;; stack-checks.fnl -- Leave out the check of the stack that begins many of the original's routines.
;;
;; The compiler put it there, to end the program with a message if it ran out of stack. It is about
;; a tenth of the work on an ordinary day.

(local ffi (require :ffi))
(local layout (require :host.layout))

(local check-stack (+ layout.slide 0xBE238))
(local push-number 0x68)             ; `push` with the size the routine needs, then `call`
(local call 0xE8)
(local call-at 5)
(local size 10)                      ; of the two instructions
(local do-nothing "\x66\x2E\x0F\x1F\x84\0\0\0\0\0")       ; one instruction of the same size

(fn checks-stack? [memory address]
  "Does the program push a number and call the check here?"
  (let [code (+ memory.bytes address)]
    (and (= (. code 0) push-number)
         (= (. code call-at) call)
         (= (+ address size (. (ffi.cast "int32_t*" (+ code call-at 1)) 0)) check-stack))))

(fn remove [memory program]
  "Take every check out of the program's code. Do so before it runs."
  (for [address program.base (- program.code-end size)]
    (when (checks-stack? memory address)
      (ffi.copy (+ memory.bytes address) do-nothing size))))

{: remove}
