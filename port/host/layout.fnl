;; layout.fnl -- Where things are in the memory the original runs in.
;;
;; Guest memory is one block, so a guest address is also an offset into it. The original is linked
;; across video memory and cannot run where it is linked: it runs `slide` above its listing address.
;; The picture follows guest memory in the same block, so that the window's thread can read it.

(local slide 0x1000000)
(local heap 0x2000000)
(local memory-size 0x5000000)
(local video memory-size)      ; the picture comes right after the memory
(local video-size 0x80000)

{: slide
 : heap
 : memory-size
 :low-size 0x110000            ; the first megabyte: BIOS data, DOS memory, the video window
 :gdt 0x800                    ; the selectors the program runs with
 :helper 0x600                 ; machine code of the host's own
 :fraction-helper 0x640        ; more of it, for `fraction-call.fnl`
 :fraction 0x660               ; where that leaves the number
 :returned 0x500               ; a called routine returns here
 :text 0x700                   ; a text for the program to draw
 :message 0x900                ; the title and the words of a message
 :mouse-returned 0x510         ; the program's mouse handler returns here
 :psp 0x1000
 :environment 0x1200
 :dos-memory 0x20000           ; handed out by DPMI 0100h
 :window 0xA0000               ; one 64 KB bank of the picture
 :bank-size 0x10000
 :ticks 0x46C                  ; the BIOS clock
 : video
 : video-size
 :palette (+ memory-size video-size)
 :bank (+ memory-size video-size 0x400)
 :beat (+ memory-size video-size 0x404)  ; counts the program's requests for input
 :typed (+ memory-size video-size 0x408) ; the last typed character + 1, or 0: nothing is typed
 :block-size (+ memory-size video-size 0x1000)
 :alignment 0x4000
 :code-selector 0x08
 :data-selector 0x10
 :psp-selector 0x18
 :environment-selector 0x20}
