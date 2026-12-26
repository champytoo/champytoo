;; extender.fnl -- The memory services of the DOS extender, interrupt 31h (DPMI).

(local unicorn (require :host.unicorn))
(local memory (require :host.memory))
(local layout (require :host.layout))
(local video (require :host.video))

(local carry 1)
(local page 0x1000)

(fn allocate [machine size]
  "The address of `size` new bytes, or nil when memory is full."
  (let [address machine.heap-top]
    (when (<= (+ address size) layout.memory-size)
      (set machine.heap-top (* page (math.ceil (/ (+ address size) page))))
      address)))

(fn read-segment-base [machine]
  "0006h: where the segment in `bx` starts."
  (let [selector (% (unicorn.get machine.cpu :ebx) 0x10000)
        base (if (= selector layout.psp-selector) layout.psp
                 (= selector layout.environment-selector) layout.environment
                 0)]
    (unicorn.put-low machine.cpu :ecx (math.floor (/ base 0x10000)))
    (unicorn.put-low machine.cpu :edx base)))

(fn allocate-low [machine]
  "0100h: memory in the first megabyte."
  (let [address machine.dos-top]
    (set machine.dos-top (+ address (* 16 (% (unicorn.get machine.cpu :ebx) 0x10000))))
    (unicorn.put-low machine.cpu :eax (/ address 16))
    (unicorn.put-low machine.cpu :edx layout.data-selector)))

(fn call-real-mode [machine]
  "0300h: an interrupt in real mode. The program only asks the video BIOS about its modes."
  (let [number (% (unicorn.get machine.cpu :ebx) 0x100)
        registers (unicorn.get machine.cpu :edi)]
    (when (or (not= number 0x10) (not (video.describe-mode machine registers)))
      (machine:miss (string.format "real mode interrupt %02x" number)))))

(fn read-version [machine]
  "0400h: DPMI 0.90 on a 486."
  (unicorn.put-low machine.cpu :eax 0x5A)
  (unicorn.put-low machine.cpu :ebx 1)
  (unicorn.put machine.cpu :ecx 4))

(fn read-free-memory [machine]
  "0500h: how much memory is left, in bytes and in pages; the rest is unknown."
  (let [at (unicorn.get machine.cpu :edi)
        free (- layout.memory-size machine.heap-top)]
    (for [i 0 11]
      (memory.write-u32 machine.memory (+ at (* 4 i))
                        (if (= i 0) free (<= i 6) (/ free page) 0xFFFFFFFF)))))

(fn allocate-high [machine]
  "0501h: memory above the first megabyte."
  (let [{: cpu} machine
        size (+ (* 0x10000 (% (unicorn.get cpu :ebx) 0x10000)) (% (unicorn.get cpu :ecx) 0x10000))
        ?address (allocate machine size)]
    (if ?address
        (let [upper (math.floor (/ ?address 0x10000))]
          (unicorn.put-low cpu :ebx upper)
          (unicorn.put-low cpu :ecx ?address)
          (unicorn.put-low cpu :esi upper)
          (unicorn.put-low cpu :edi ?address))
        (unicorn.put-flag cpu carry true))))

(fn accept []
  "A request that needs no action here: freeing or locking memory."
  nil)

(local services
  {0x0006 read-segment-base 0x0100 allocate-low 0x0101 accept 0x0300 call-real-mode
   0x0400 read-version 0x0500 read-free-memory 0x0501 allocate-high 0x0502 accept 0x0600 accept
   0x0601 accept})

(fn serve [machine]
  "Answer interrupt 31h."
  (let [number (% (unicorn.get machine.cpu :eax) 0x10000)
        ?service (. services number)]
    (unicorn.put-flag machine.cpu carry false)
    (if ?service
        (?service machine)
        (do (machine:miss (string.format "extender service %04x" number))
            (unicorn.put-flag machine.cpu carry true)))))

{: allocate : serve}
