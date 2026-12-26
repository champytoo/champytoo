;; painter.fnl -- Paint what the original draws, at the window's own resolution.
;;
;; The commands come from `host/drawing.fnl`. Boxes and lines stay sharp, texts keep the pixels of
;; the game's own fonts, and pictures are smoothed.

(local ffi (require :ffi))
(local lettering (require :app.lettering))
(local video (require :host.video))

(local color-count 256)
(local most-level 63)
(local shaded 0.59)          ; the original's darker colors against the bright ones
(local pattern-size 16)

(fn make-painter [read-game-font]
  "A painter with empty surfaces. `read-game-font` returns the data of a game font by its number."
  {:lettering (lettering.make-lettering read-game-font)
   :factor 0
   :colors (fcollect [_ 1 color-count] [0 0 0])    ; red, green and blue, 0 to 1
   :surfaces {}
   :blocks {}})

(fn make-surface [width height factor]
  "A canvas for a part of the original's picture."
  (let [canvas (love.graphics.newCanvas (math.floor (+ 0.5 (* factor width)))
                                        (math.floor (+ 0.5 (* factor height))) {:dpiscale 1})]
    (canvas:setFilter :linear :linear)
    canvas))

(fn enlarge [canvas scale]
  "A larger copy of a canvas, in its place."
  (let [(width height) (canvas:getDimensions)
        new (make-surface width height scale)]
    (new:renderTo (fn [] (love.graphics.draw canvas 0 0 0 scale scale)))
    (canvas:release)
    new))

(fn use-factor [painter factor]
  "Have at least `factor` pixels for each of the original's. What is painted already is enlarged."
  (when (< painter.factor factor)
    (let [scale (/ factor painter.factor)]
      (each [_ name (ipairs [:page :screen])]
        (let [?old (. painter.surfaces name)]
          (set (. painter.surfaces name)
               (if ?old (enlarge ?old scale) (make-surface video.width video.height factor)))))
      (each [_ block (pairs painter.blocks)] (set block.canvas (enlarge block.canvas scale)))
      (set painter.factor factor))))

(fn choose-color [painter index]
  "Paint with a color of the palette."
  (let [[red green blue] (. painter.colors (+ index 1))]
    (love.graphics.setColor red green blue)))

(fn fill [{: factor} x y width height]
  "Fill a box given in the original's pixels."
  (love.graphics.rectangle :fill (* factor x) (* factor y) (* factor width) (* factor height)))

(fn set-palette [painter {: colors}]
  "Take the colors to paint with from now on."
  (let [level (fn [at] (/ (colors:byte at) most-level))]
    (for [index 0 (- color-count 1)]
      (let [at (* 3 index)]
        (set (. painter.colors (+ index 1))
             [(level (+ at 1)) (level (+ at 2)) (level (+ at 3))])))))

(fn paint-box [painter {: x : y : width : height : color}]
  "A filled box."
  (choose-color painter color)
  (fill painter x y width height))

(fn paint-shade [painter {: x : y : width : height}]
  "Make a part darker."
  (love.graphics.setBlendMode :multiply :premultiplied)
  (love.graphics.setColor shaded shaded shaded)
  (fill painter x y width height)
  (love.graphics.setBlendMode :alpha))

(fn paint-dashes [start end pattern paint]
  "Call `paint` with the start and size of each dash of a line from `start` to `end`."
  (var ?dash nil)
  (for [at start (+ end 1)]
    (let [on? (and (<= at end)
                   (not= 0 (bit.band pattern (bit.lshift 1 (% at pattern-size)))))]
      (if (and on? (not ?dash)) (set ?dash at)
          (and ?dash (not on?)) (do (paint ?dash (- at ?dash)) (set ?dash nil))))))

(fn paint-line [painter {: x : y : to-x : to-y : color : pattern}]
  "A line as wide as one of the original's pixels."
  (choose-color painter color)
  (if (= x to-x) (paint-dashes (math.min y to-y) (math.max y to-y) pattern
                               (fn [start size] (fill painter x start 1 size)))
      (= y to-y) (paint-dashes (math.min x to-x) (math.max x to-x) pattern
                               (fn [start size] (fill painter start y size 1)))
      (let [middle (fn [at] (* painter.factor (+ at 0.5)))]
        (love.graphics.setLineWidth painter.factor)
        (love.graphics.line (middle x) (middle y) (middle to-x) (middle to-y)))))

(fn paint-text [painter command]
  "A text."
  (choose-color painter command.color)
  (lettering.write painter.lettering painter.factor command))

(fn keep [{: factor : blocks : surfaces} {: surface : x : y : width : height : block}]
  "Remember a part of a surface."
  (let [?old (. blocks block)
        fits? (and ?old (= ?old.width width) (= ?old.height height))
        canvas (if fits? ?old.canvas (make-surface width height factor))]
    (when (and ?old (not fits?)) (?old.canvas:release))
    (set (. blocks block) {: canvas : width : height})
    (love.graphics.setCanvas canvas)
    (love.graphics.draw (. surfaces surface) (* factor (- x)) (* factor (- y)))))

(fn make-image [{: colors} {: width : height : pixels}]
  "An image of a picture given as places in the palette."
  (let [data (love.image.newImageData width height)
        bytes (ffi.cast "uint8_t*" (data:getFFIPointer))
        from (ffi.cast "const uint8_t*" pixels)
        levels (ffi.new "uint8_t[?]" (* 4 color-count) 255)]
    (each [index color (ipairs colors)]
      (each [part level (ipairs color)]
        (set (. levels (+ (* 4 (- index 1)) part -1)) (math.floor (+ 0.5 (* 255 level))))))
    (let [to (ffi.cast "uint32_t*" bytes)
          whole (ffi.cast "uint32_t*" levels)]
      (for [place 0 (- (* width height) 1)]
        (set (. to place) (. whole (. from place)))))
    (let [image (love.graphics.newImage data)]
      (image:setFilter :linear :linear)
      image)))

(fn put [{: factor : blocks &as painter} {: x : y : block : pixels &as command}]
  "Put a remembered part or a picture on a surface."
  (if pixels (let [image (make-image painter command)]
               (love.graphics.draw image (* factor x) (* factor y) 0 factor factor)
               (love.graphics.setCanvas)
               (image:release))
      (. blocks block) (love.graphics.draw (. blocks block :canvas) (* factor x) (* factor y))))

(fn show-page [{: surfaces}]
  "Copy the page to the screen."
  (love.graphics.draw surfaces.page))

(fn change-pointer [painter {: shape}]
  "Take the pointer's shape. The window knows better than the original where it is."
  (when (not= shape painter.pointer-shape)
    (set painter.pointer-shape shape)
    (let [size (math.sqrt (length shape))
          data (love.image.newImageData size size)]
      (for [place 0 (- (length shape) 1)]
        (let [index (shape:byte (+ place 1))
              [red green blue] (. painter.colors (+ index 1))]
          (data:setPixel (% place size) (math.floor (/ place size)) red green blue
                         (if (= index 0) 0 1))))
      (set painter.pointer (love.graphics.newImage data))
      (painter.pointer:setFilter :nearest :nearest))))

(fn draw-pointer [{: pointer} x y scale]
  "Draw the pointer in the window, if the original has shown one yet."
  (when pointer (love.graphics.draw pointer x y 0 scale scale)))

(fn get-screen [{: surfaces}]
  "The canvas with the finished picture."
  surfaces.screen)

(local actions {:fill paint-box
                :shade paint-shade
                :line paint-line
                :text paint-text
                :palette set-palette
                :pointer change-pointer
                : keep
                : put
                :show show-page})

(fn paint [painter commands]
  "Carry out commands in order."
  (love.graphics.push :all)
  (love.graphics.reset)
  (each [_ {: kind : surface &as command} (ipairs commands)]
    (love.graphics.setCanvas (. painter.surfaces (if (= kind :show) :screen (or surface :page))))
    (love.graphics.setColor 1 1 1)
    ((. actions kind) painter command))
  (love.graphics.pop))

{: make-painter : use-factor : paint : get-screen : draw-pointer}
