;; video.fnl -- The graphics card: a 640x480 picture in 256 colors, seen through a 64 KB window.

(local ffi (require :ffi))
(local unicorn (require :host.unicorn))
(local memory (require :host.memory))
(local layout (require :host.layout))

(local width 640)
(local height 480)
(local picture-size (* width height))
(local palette-size 768)
(local vesa-success 0x4F)
(local palette-index-port 0x3C8)
(local palette-port 0x3C9)
(local status-port 0x3DA)

(fn make-video []
  "A graphics card that has shown nothing yet."
  {:palette-at 0 :retrace 0})

(fn get-bank-place [guest]
  "The part of the picture that the window shows now."
  (+ guest.bytes layout.video (* layout.bank-size (. guest.bytes layout.bank))))

(fn choose-bank [guest bank]
  "Show another part of the picture in the window."
  (let [window (+ guest.bytes layout.window)]
    (ffi.copy (get-bank-place guest) window layout.bank-size)
    (set (. guest.bytes layout.bank) (bit.band bank 7))
    (ffi.copy window (get-bank-place guest) layout.bank-size)))

(fn copy-picture [guest to]
  "Copy the picture's palette indexes to `to`, without disturbing the program."
  (let [start (* layout.bank-size (. guest.bytes layout.bank))]
    (ffi.copy to (+ guest.bytes layout.video) picture-size)
    (when (< start picture-size)
      (ffi.copy (+ to start) (+ guest.bytes layout.window)
                (math.min layout.bank-size (- picture-size start))))))

(fn copy-screen [guest to]
  "Copy the picture to `to`, and its palette after it."
  (copy-picture guest to)
  (ffi.copy (+ to picture-size) (+ guest.bytes layout.palette) palette-size))

(fn scale-level [level]
  "One of the card's 64 levels of a color as one of 256."
  (math.floor (/ (* level 255) 63)))

(fn serve [machine]
  "Answer interrupt 10h."
  (let [request (% (unicorn.get machine.cpu :eax) 0x10000)]
    (if (= request 0x4F02) (unicorn.put-low machine.cpu :eax vesa-success)
        (= request 0x4F05)
        (do (when (= 0 (bit.band (unicorn.get machine.cpu :ebx) 0x100))
              (let [bank (unicorn.get machine.cpu :edx)]
                (machine.while-alone (fn [] (choose-bank machine.memory bank)))))
            (unicorn.put-low machine.cpu :eax vesa-success))
        (= (math.floor (/ request 0x100)) 0x0F) (unicorn.put-low machine.cpu :eax 0x5003)
        (not= (math.floor (/ request 0x100)) 0)
        (machine:miss (string.format "video service %04x" request)))))

(fn describe-mode [machine registers]
  "Answer the VESA questions the program asks in real mode; false for any other."
  (let [guest machine.memory
        request (memory.read-u16 guest (+ registers 0x1C))
        segment (memory.read-u16 guest (+ registers 0x22))
        at (+ (* 16 segment) (memory.read-u16 guest registers))
        put-words (fn [first words]
                    (each [i word (ipairs words)]
                      (memory.write-u16 guest (+ first (* 2 (- i 1))) word)))
        known? (case request
                 0x4F00 (do (memory.write-string guest at "VESA")
                            (put-words (+ at 4) [0x102])
                            true)
                 ;; attributes, window, granularity 64, size 64, segment, -, function (2), row
                 0x4F01 (do (put-words at [0x1B 7 64 64 (/ layout.window 16) 0 0 0 width
                                           width height 0x1008 0x0801 1])
                            true))]
    (when known? (memory.write-u16 guest (+ registers 0x1C) vesa-success))
    (or known? false)))

(fn write-port [machine port size value]
  "The program sets colors through two ports."
  (let [{: video : memory} machine]
    (for [i 0 (- size 1)]
      (let [part (bit.band (bit.rshift value (* 8 i)) 0xFF)
            number (+ port i)]
        (if (= number palette-index-port) (set video.palette-at (* 3 part))
            (= number palette-port)
            (do (set (. memory.bytes (+ layout.palette (% video.palette-at palette-size)))
                     (bit.band part 63))
                (set video.palette-at (+ video.palette-at 1))))))))

(fn read-port [machine port]
  "The program waits for the screen's retrace, so its bit has to come and go."
  (if (= port status-port)
      (do (set machine.video.retrace (- 9 machine.video.retrace))
          machine.video.retrace)
      0))

{: make-video
 : copy-picture
 : copy-screen
 : scale-level
 : serve
 : describe-mode
 : write-port
 : read-port
 : width
 : height
 : picture-size
 : palette-size}
