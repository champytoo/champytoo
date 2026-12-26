;; canvas.fnl -- Carry out the commands of `host/drawing.fnl` in plain memory, pixel by pixel.

(local ffi (require :ffi))
(local font (require :io.font))
(local setup (require :test.setup))
(local disk (require :host.disk))
(local video (require :host.video))

(local font-count 7)
(local pattern-size 16)
(local solid 0xFFFF)

(fn read-fonts []
  "The game's fonts, by number."
  (let [game-disk (disk.make-disk setup.game-folder (setup.make-folder))]
    (fcollect [number 1 font-count]
      (font.read (disk.read-file (disk.find-path game-disk (.. "my" number ".fnt")))))))

(fn make-canvas []
  "An empty page and screen, with the game's fonts."
  {:page (ffi.new "uint8_t[?]" video.picture-size)
   :screen (ffi.new "uint8_t[?]" video.picture-size)
   :blocks {}
   :counts {}
   :fonts (read-fonts)})

(fn set-pixel [pixels x y color]
  "Color one pixel."
  (set (. pixels (+ x (* y video.width))) color))

(fn color-box [{: page} {: x : y : width : height} choose-color]
  "Give each pixel of a box the color that `choose-color` makes of the old one."
  (for [row y (+ y height -1)]
    (for [column x (+ x width -1)]
      (let [place (+ column (* row video.width))]
        (set (. page place) (choose-color (. page place)))))))

(fn draw-straight [{: page} {: x : y : color : pattern} reach across?]
  "A line along a row or a column, with gaps where its pattern has them."
  (let [start (if across? x y)]
    (for [i 0 reach]
      (when (not= 0 (bit.band pattern (bit.lshift 1 (% (+ start i) pattern-size))))
        (if across? (set-pixel page (+ x i) y color) (set-pixel page x (+ y i) color))))))

(fn draw-slanted [{: page} {: x : y : to-x : to-y : color}]
  "Any other line, from left to right by Bresenham's rule. It has no gaps."
  (let [width (- to-x x)
        height (math.abs (- to-y y))
        down (if (< y to-y) 1 -1)
        steep? (< width height)
        (long short) (if steep? (values height width) (values width height))]
    (var error-now (- (* 2 short) long))
    (var (column row) (values x y))
    (for [_ 0 long]
      (set-pixel page column row color)
      (let [aside? (<= 0 error-now)]
        (set error-now (+ error-now (* 2 (if aside? (- short long) short))))
        (when (or aside? (not steep?)) (set column (+ column 1)))
        (when (or aside? steep?) (set row (+ row down)))))))

(fn draw-line [canvas {: x : y : to-x : to-y &as line}]
  "A line in any direction."
  (let [turned (collect [key value (pairs line) &into {:x to-x :y to-y :to-x x :to-y y}]
                 (when (or (= key :color) (= key :pattern)) (values key value)))]
    (if (= x to-x) (draw-straight canvas (if (< to-y y) turned line) (math.abs (- to-y y)) false)
        (= y to-y) (draw-straight canvas (if (< to-x x) turned line) (math.abs (- to-x x)) true)
        (draw-slanted canvas (if (< to-x x) turned line)))))

(fn draw-text [{: page : fonts} {: x : y : text : color : narrowest &as command}]
  "A text in one of the game's fonts."
  (let [{: characters} (. fonts command.font)]
    (accumulate [left x code (text:gmatch ".")]
      (let [{: width : pixels} (assert (. characters (code:byte)) (.. "no character " code))]
        (each [_ [column row] (ipairs pixels)] (set-pixel page (+ left column) (+ y row) color))
        (+ left (math.max width narrowest))))))

(fn copy-rows [to to-start to-width from from-start from-width width height]
  "Copy a box between two pictures that may have rows of different lengths."
  (for [row 0 (- height 1)]
    (ffi.copy (+ to to-start (* row to-width)) (+ from from-start (* row from-width)) width)))

(fn keep-part [canvas {: surface : x : y : width : height : block}]
  "Remember a part of a surface."
  (let [pixels (ffi.new "uint8_t[?]" (* width height))]
    (copy-rows pixels 0 width (. canvas surface) (+ x (* y video.width)) video.width width height)
    (set (. canvas.blocks block) pixels)))

(fn put-part [canvas {: surface : x : y : width : height : block : pixels}]
  "Put a remembered part or a picture on a surface."
  (let [from (if block (. canvas.blocks block) (ffi.cast "const uint8_t*" pixels))]
    (copy-rows (. canvas surface) (+ x (* y video.width)) video.width from 0 width width height)))

(local actions
       {:fill (fn [canvas {: color &as part}] (color-box canvas part (fn [] color)))
        :shade (fn [canvas {: color &as part}]
                 (color-box canvas part (fn [old] (bit.bxor old color))))
        :line draw-line
        :text draw-text
        :keep keep-part
        :put put-part
        :pointer put-part
        :palette (fn [])
        :show (fn [{: page : screen}] (ffi.copy screen page video.picture-size))})

(fn count [counts {: kind : surface : pixels : pattern : narrowest &as command}]
  "Count the commands of each kind, so that a test can tell what it has tried."
  (let [name (if pixels (.. surface " pixels " command.width "x" command.height)
                 surface (.. kind " " surface)
                 (and pattern (not= pattern solid)) (.. kind " with gaps")
                 (and narrowest (not= narrowest 0)) (.. kind " with room")
                 kind)]
    (set (. counts name) (+ 1 (or (. counts name) 0)))))

(fn apply [canvas command]
  "Carry out one command."
  (count canvas.counts command)
  ((. actions command.kind) canvas command))

{: make-canvas : apply}
