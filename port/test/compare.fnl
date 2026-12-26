;; compare.fnl -- Compare all the memory of two machines that did the same thing in different ways.

(local ffi (require :ffi))
(local layout (require :host.layout))
(local memory (require :host.memory))
(local unicorn (require :host.unicorn))

(local stack-end (+ layout.slide 0xF6F1C))      ; the lowest address the stack may reach
(local helper-size 0x70)

(fn find-stack [game]
  "The whole stack, as scratch for `compare-memory`."
  (let [start (memory.read-u32 game.memory stack-end)]
    [(- start layout.slide) (- game.program.stack start)]))

(fn compare-memory [one other scratch]
  "Raise at the first byte that differs, other than in `scratch`: `[address size]`, by listing. What
routines have left below the stack pointer means nothing either."
  (each [_ {:memory guest : cpu} (ipairs [one other])]
    (each [_ [address size] (ipairs scratch)]
      (ffi.fill (+ guest.bytes address layout.slide) size))
    (ffi.fill (+ guest.bytes layout.helper) helper-size)
    (let [stack-start (memory.read-u32 guest stack-end)]
      (ffi.fill (+ guest.bytes stack-start) (- (unicorn.get cpu :esp) stack-start))))
  (for [address 0 (- one.heap-top 1)]
    (when (not= (. one.memory.bytes address) (. other.memory.bytes address))
      (error (string.format "memory differs at %x" address) 0))))

{: find-stack : compare-memory}
