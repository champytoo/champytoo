;; original.fnl -- The original game as the window sees it: a picture, and somewhere to send input.

(local memory (require :host.memory))
(local layout (require :host.layout))
(local video (require :host.video))

(fn start [options]
  "Start the original on its own thread."
  (let [block (love.data.newByteData (+ layout.block-size layout.alignment))
        original {: block
                  :memory (memory.make-memory (block:getFFIPointer))
                  :thread (love.thread.newThread "app/original-thread.lua")
                  :input (love.thread.newChannel)
                  :news (love.thread.newChannel)
                  :beat 0
                  :beat-at (love.timer.getTime)}]
    (original.thread:start block options original.input original.news)
    original))

(fn send-mouse [original x y buttons]
  "The mouse is at `x`, `y` on the picture with `buttons` down: 1 left, 2 right."
  (original.input:push {:kind :mouse : x : y : buttons}))

(fn send-key [original code]
  "A key was pressed: its BIOS code."
  (original.input:push {:kind :key : code}))

(fn take-news [original]
  "The next thing the original reports, or nil: `:kind` is `:log` or `:ended`."
  (original.news:pop))

(fn get-silence [original]
  "For how many seconds the original has not asked for input: it is computing."
  (let [beat (memory.read-u32 original.memory layout.beat)
        now (love.timer.getTime)]
    (when (not= beat original.beat)
      (set original.beat beat)
      (set original.beat-at now))
    (- now original.beat-at)))

(fn copy-picture [original to]
  "Copy the picture's palette indexes to `to`."
  (video.copy-picture original.memory to))

(fn get-color [original index]
  "The red, green and blue of a palette index, 0 to 255 each."
  (let [at (+ original.memory.bytes layout.palette (* 3 index))]
    (values (video.scale-level (. at 0))
            (video.scale-level (. at 1))
            (video.scale-level (. at 2)))))

{: start : send-mouse : send-key : take-news : get-silence : copy-picture : get-color}
