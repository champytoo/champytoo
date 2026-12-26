;; play.fnl -- Play the original from a terminal, one step at a time, without a window.
;;
;;     luajit port/test/run.lua play FROM TO STEP ...
;;
;; FROM is a snapshot in work/states, or `boot`; TO is the name of the snapshot to leave there. A
;; STEP is `3`, press control 3; `right:3`, with the right button; `drag:3,5`, drag control 3 onto
;; 5; `at:320,200`, click there; `type:Text`, type it and press Enter; or `wait`. It prints the
;; controls after each step and the processor time so far, and saves the last picture as TO.bmp.

(local ffi (require :ffi))
(local driver (require :test.driver))
(local setup (require :test.setup))
(local layout (require :host.layout))
(local snapshot (require :host.snapshot))
(local video (require :host.video))

(local folder "work/states/")
(local right-button 2)
(local bitmap-header 1078)          ; the size of all that comes before the pixels

(fn number->bytes [value]
  "A number as four bytes, the lowest first."
  (string.char (bit.band value 255) (bit.band (bit.rshift value 8) 255)
               (bit.band (bit.rshift value 16) 255) (bit.band (bit.rshift value 24) 255)))

(fn save-picture [game path]
  "Save the picture as a Windows bitmap."
  (let [{: width : height} video
        size (* width height)
        pixels (ffi.new "uint8_t[?]" size)
        file (assert (io.open path :wb))
        numbers [(+ bitmap-header size) 0 bitmap-header
                 40 width (- height) 0x80001 0 size 0 0 256 0]
        level (fn [index part]
                (string.char (video.scale-level
                              (. game.memory.bytes (+ layout.palette (* 3 index) part)))))]
    (video.copy-picture game.memory pixels)
    (file:write :BM)
    (each [_ number (ipairs numbers)] (file:write (number->bytes number)))
    (for [index 0 255] (file:write (level index 2) (level index 1) (level index 0) "\0"))
    (file:write (ffi.string pixels size))
    (file:close)))

(fn take-step [game step]
  "Do one step of the command line."
  (case (step:match "^(%a*):?(.*)$")
    (:right number) (driver.press game (tonumber number) right-button)
    (:at place) (let [(x y) (place:match "(%d+),(%d+)")]
                  (driver.click game (tonumber x) (tonumber y)))
    (:drag places) (let [(from to) (places:match "(%d+),(%d+)")]
                     (driver.drag game (tonumber from) (tonumber to)))
    (:type text) (driver.type-text game text)
    (:wait _) (driver.continue game)
    (_ number) (driver.press game (tonumber number))))

(fn run [from to ...]
  "Go from one snapshot to another."
  (let [game (driver.attach (setup.make-game))
        began (os.clock)]
    (if (= from :boot) (driver.start game) (snapshot.restore game (.. folder from)))
    (each [_ step (ipairs [...])]
      (take-step game step)
      (print (string.format "%-14s %6.1f s  controls %s" step (- (os.clock) began)
                            (table.concat (driver.list-numbers game) " "))))
    (save-picture game (.. folder to ".bmp"))
    (snapshot.save game (.. folder to))))

{: run}
