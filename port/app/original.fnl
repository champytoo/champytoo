;; original.fnl -- The original game as the window sees it: a picture, and somewhere to send input.

(local ffi (require :ffi))
(local memory (require :host.memory))
(local layout (require :host.layout))
(local controls (require :host.controls))
(local text-field (require :host.text-field))
(local video (require :host.video))

(local long-silence 0.1)     ; seconds: the original computes and finishes no picture meanwhile

(fn start [options]
  "Start the original on its own thread. That puts each finished picture, with its palette, in
`shown`, and `turns` lets only one thread at a time at any picture. The commands to draw it
yourself go to `drawings`."
  (let [block (love.data.newByteData (+ layout.block-size layout.alignment))
        shown (love.data.newByteData (+ video.picture-size video.palette-size))
        original {: block
                  : shown
                  :screen (ffi.cast "uint8_t*" (shown:getFFIPointer))
                  :turns (love.thread.newChannel)
                  :drawings (love.thread.newChannel)
                  :memory (memory.make-memory (block:getFFIPointer))
                  :thread (love.thread.newThread "app/original-thread.lua")
                  :input (love.thread.newChannel)
                  :news (love.thread.newChannel)
                  :beat 0
                  :beat-at (love.timer.getTime)}]
    (original.thread:start block shown options original.input original.news original.turns
                            original.drawings)
    original))

(fn send-mouse [original x y buttons]
  "The mouse is at `x`, `y` on the picture with `buttons` down: 1 left, 2 right."
  (original.input:push {:kind :mouse : x : y : buttons}))

(fn send-key [original code]
  "A key was pressed: its BIOS code."
  (original.input:push {:kind :key : code}))

(fn ask-to-leave [original]
  "Let the original stop when it next asks for input, and keep the game."
  (original.input:push {:kind :leave}))

(fn take-news [original]
  "The next thing the original reports, or nil: `:kind` is `:log` or `:ended`."
  (original.news:pop))

(fn take-commands [original]
  "The next commands for drawing, see `host/drawing.fnl`, or nil."
  (original.drawings:pop))

(fn get-silence [original]
  "For how many seconds the original has not asked for input: it is computing."
  (let [beat (memory.read-u32 original.memory layout.beat)
        now (love.timer.getTime)]
    (when (not= beat original.beat)
      (set original.beat beat)
      (set original.beat-at now))
    (- now original.beat-at)))

(fn list-controls [original]
  "What can be clicked now: tables with `:number`, `:x`, `:y`, `:width` and `:height`."
  (controls.list-controls original.memory))

(fn get-last-character [original]
  "The code of the last typed character, 0 if there is none yet, or nil if nothing is being typed."
  (text-field.get-last-character original.memory))

(fn copy-picture [original to]
  "Copy the last finished picture's palette indexes to `to`. While the original computes for long,
take the picture as it is, for that shows how far it has got."
  (let [silent? (< long-silence (get-silence original))]
    (original.turns:performAtomic
      (fn []
        (when silent? (video.copy-screen original.memory original.screen))
        (ffi.copy to original.screen video.picture-size)))))

(fn get-color [original index]
  "The red, green and blue of a palette index of that picture, 0 to 255 each."
  (let [at (+ original.screen video.picture-size (* 3 index))]
    (values (video.scale-level (. at 0))
            (video.scale-level (. at 1))
            (video.scale-level (. at 2)))))

{: start
 : send-mouse
 : send-key
 : ask-to-leave
 : take-news
 : take-commands
 : get-silence
 : list-controls
 : get-last-character
 : copy-picture
 : get-color}
