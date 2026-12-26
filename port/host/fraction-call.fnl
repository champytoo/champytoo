;; fraction-call.fnl -- Call a routine of the original that returns a number with a fraction.
;;
;; It leaves the number in the processor's unit for these, from where a bit of machine code
;; stores it.

(local ffi (require :ffi))
(local layout (require :host.layout))
(local memory (require :host.memory))

(local code (.. "\xFF\xD1"                          ; call ecx
                "\xDD\x1D"                          ; fstp qword, to the address that follows
                (ffi.string (ffi.new "uint32_t[1]" layout.fraction) 4)
                "\xC3"))                            ; ret

(fn call [machine listing registers]
  "Call it by listing address, with `registers` other than `ecx`."
  (let [{:memory guest} machine]
    (memory.write-string guest layout.fraction-helper code)
    (set registers.ecx (+ listing layout.slide))
    (machine:call (- layout.fraction-helper layout.slide) registers)
    (tonumber (. (ffi.cast "double*" (+ guest.bytes layout.fraction)) 0))))

{: call}
