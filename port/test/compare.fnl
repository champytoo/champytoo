;; compare.fnl -- Compare all the memory of two machines that did the same thing in different ways.

(local ffi (require :ffi))
(local layout (require :host.layout))
(local unicorn (require :host.unicorn))

(local stack-size 0x1000)       ; what routines leave below the stack pointer means nothing
(local helper-size 32)

(fn compare-memory [one other scratch]
  "Raise at the first byte that differs, other than in `scratch`: `[address size]`, by listing."
  (each [_ {: memory : cpu} (ipairs [one other])]
    (each [_ [address size] (ipairs scratch)]
      (ffi.fill (+ memory.bytes address layout.slide) size))
    (ffi.fill (+ memory.bytes layout.helper) helper-size)
    (ffi.fill (+ memory.bytes (- (unicorn.get cpu :esp) stack-size)) stack-size))
  (for [address 0 (- one.heap-top 1)]
    (when (not= (. one.memory.bytes address) (. other.memory.bytes address))
      (error (string.format "memory differs at %x" address) 0))))

{: compare-memory}
