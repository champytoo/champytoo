;; lettering.fnl -- Write the original's texts in the game's own fonts, pixel for pixel.

(local font (require :io.font))

(local font-count 7)

(fn draw-characters [{: characters : height}]
  "An image with all characters of a font side by side, and the part of it that shows each."
  (let [whole (accumulate [sum 0 _ {: width} (pairs characters)] (+ sum width))
        data (love.image.newImageData whole height)
        parts {}]
    (accumulate [left 0 code {: width : pixels} (pairs characters)]
      (do (each [_ [x y] (ipairs pixels)] (data:setPixel (+ left x) y 1 1 1 1))
          (set (. parts code) (love.graphics.newQuad left 0 width height whole height))
          (+ left width)))
    (let [image (love.graphics.newImage data)]
      (image:setFilter :nearest :nearest)
      (values image parts))))

(fn make-lettering [read-game-font]
  "The game's fonts, ready to write with; `read-game-font` returns the data of one by its number."
  (fcollect [number 1 font-count]
    (let [bitmaps (font.read (read-game-font number))
          (image parts) (draw-characters bitmaps)]
      {: image : parts :characters bitmaps.characters})))

(fn write [lettering factor {: x : y : text : narrowest &as command}]
  "Carry out a command to write a text, `factor` pixels for each of the original's."
  (let [{: image : parts : characters} (. lettering command.font)]
    (accumulate [left x character (text:gmatch ".")]
      (let [code (character:byte)
            ?known (. characters code)]
        (when ?known
          (love.graphics.draw image (. parts code) (* factor left) (* factor y) 0 factor factor))
        (+ left (math.max narrowest (if ?known ?known.width 0)))))))

{: make-lettering : write}
