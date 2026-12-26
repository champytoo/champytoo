;; picture.fnl -- Show the original's picture in the window, as large as fits, always 4:3.

(local ffi (require :ffi))
(local original (require :app.original))
(local painter (require :app.painter))
(local video (require :host.video))

(local color-count 256)

;; The original's picture holds palette indexes; the graphics card looks up their colors.
(local look-up "
uniform Image palette;
vec4 effect(vec4 color, Image indexes, vec2 at, vec2 screen_at) {
  float index = floor(Texel(indexes, at).r * 255.0 + 0.5);
  return vec4(Texel(palette, vec2((index + 0.5) / 256.0, 0.5)).rgb, 1.0);
}")

(fn make-picture [read-game-font]
  "The images the picture goes through on its way to the screen. `read-game-font` returns the data
of one of the game's fonts by its number."
  (let [indexes (love.image.newImageData video.width video.height :r8)
        colors (love.image.newImageData color-count 1)
        picture {: indexes
                 : colors
                 :painter (painter.make-painter read-game-font)
                 :shader (love.graphics.newShader look-up)
                 :image (love.graphics.newImage indexes)
                 :palette (love.graphics.newImage colors)}]
    (picture.image:setFilter :nearest :nearest)
    (picture.palette:setFilter :nearest :nearest)
    picture))

(fn update-pixels [picture game]
  "Take the original's current picture."
  (original.copy-picture game (ffi.cast "uint8_t*" (picture.indexes:getFFIPointer)))
  (for [index 0 (- color-count 1)]
    (let [(red green blue) (original.get-color game index)]
      (picture.colors:setPixel index 0 (/ red 255) (/ green 255) (/ blue 255) 1)))
  (picture.palette:replacePixels picture.colors)
  (picture.image:replacePixels picture.indexes))

(fn paint-news [picture game]
  "Paint what the original has drawn since the last time."
  (var ?commands (original.take-commands game))
  (while ?commands
    (painter.paint picture.painter ?commands)
    (set ?commands (original.take-commands game))))

(fn fit [width height]
  "Where the picture goes in a window of this size: its corner and its scale."
  (let [scale (math.min (/ width video.width) (/ height video.height))]
    (values (/ (- width (* scale video.width)) 2) (/ (- height (* scale video.height)) 2) scale)))

(fn get-enlarged [picture factor]
  "A canvas with every pixel `factor` pixels wide, so that the last step to the window stays sharp."
  (when (not= picture.factor factor)
    (set picture.factor factor)
    (set picture.canvas (love.graphics.newCanvas (* factor video.width) (* factor video.height)
                                                 {:dpiscale 1}))
    (picture.canvas:setFilter :linear :linear))
  picture.canvas)

(fn enlarge-pixels [picture factor]
  "The original's own pixels, enlarged."
  (let [canvas (get-enlarged picture factor)]
    (picture.shader:send :palette picture.palette)
    (love.graphics.setCanvas canvas)
    (love.graphics.setShader picture.shader)
    (love.graphics.draw picture.image 0 0 0 factor factor)
    (love.graphics.setShader)
    (love.graphics.setCanvas)
    canvas))

(fn choose-factor [scale]
  "How many pixels to paint for each of the original's, for the best result in the window."
  (math.max 1 (math.ceil (* scale (love.graphics.getDPIScale)))))

(fn update [picture game]
  "Keep up with the original."
  (let [(_ _ scale) (fit (love.graphics.getDimensions))]
    (painter.use-factor picture.painter (choose-factor scale))
    (paint-news picture game)
    (when picture.pixels? (update-pixels picture game))))

(fn switch [picture]
  "Change between the painted picture and the original's own pixels."
  (set picture.pixels? (not picture.pixels?)))

(fn draw [picture ?pointer]
  "Draw the picture in the middle of the window, with the pointer at `?pointer`."
  (let [(x y scale) (fit (love.graphics.getDimensions))
        canvas (if picture.pixels? (enlarge-pixels picture (choose-factor scale))
                   (painter.get-screen picture.painter))
        smaller (/ (* scale video.width) (canvas:getWidth))]
    (love.graphics.draw canvas x y 0 smaller smaller)
    (when (and ?pointer (not picture.pixels?))
      (painter.draw-pointer picture.painter (+ x (* scale ?pointer.x)) (+ y (* scale ?pointer.y))
                            scale))))

(fn keep-inside [x y]
  "The place on the picture nearest to `x`, `y`."
  (values (math.max 0 (math.min (- video.width 1) x))
          (math.max 0 (math.min (- video.height 1) y))))

(fn window->picture [window-x window-y width height]
  "The place on the picture under a place in a window of this size, kept inside the picture."
  (let [(x y scale) (fit width height)]
    (keep-inside (/ (- window-x x) scale) (/ (- window-y y) scale))))

{: make-picture : update : switch : draw : fit : keep-inside : window->picture}
