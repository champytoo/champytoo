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

;; The original's C library shares out memory from several regions, each with a list of free blocks.
(local first-region (+ layout.slide 0xF6EDC))
(local region {:next 8 :free 0x20})
(local block {:next 8 :used 12})             ; what a free block needs for the list itself

(fn clear-free-memory [guest]
  "Forget what was in memory that the program has given back."
  (var at (memory.read-u32 guest first-region))
  (while (not= at 0)
    (let [head (+ at region.free)]
      (var free (memory.read-u32 guest (+ head block.next)))
      (while (not= free head)
        (ffi.fill (+ guest.bytes free block.used) (- (memory.read-u32 guest free) block.used))
        (set free (memory.read-u32 guest (+ free block.next)))))
    (set at (memory.read-u32 guest (+ at region.next)))))

(fn compare-memory [one other scratch]
  "Raise at the first byte that differs, other than in `scratch`: `[address size]`, by listing. What
routines have left below the stack pointer or in memory given back means nothing either."
  (each [_ {:memory guest : cpu} (ipairs [one other])]
    (each [_ [address size] (ipairs scratch)]
      (ffi.fill (+ guest.bytes address layout.slide) size))
    (clear-free-memory guest)
    (ffi.fill (+ guest.bytes layout.helper) helper-size)
    (let [stack-start (memory.read-u32 guest stack-end)]
      (ffi.fill (+ guest.bytes stack-start) (- (unicorn.get cpu :esp) stack-start))))
  (for [address 0 (- one.heap-top 1)]
    (when (not= (. one.memory.bytes address) (. other.memory.bytes address))
      (error (string.format "memory differs at %x" address) 0))))

{: find-stack : compare-memory}
