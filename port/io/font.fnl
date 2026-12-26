;; font.fnl -- Read a Windows bitmap font, the format of the game's `.FNT` files.

(local height-at 0x58)
(local first-code-at 0x5F)
(local last-code-at 0x60)
(local widths-at 0x76)               ; for each character, its width and where its pixels are
(local entry-size 4)
(local column-width 8)               ; pixels are stored in columns, one byte for each row

(fn read-u16 [data at]
  "The unsigned 16-bit number at `at`, counted from 0."
  (let [(low high) (data:byte (+ at 1) (+ at 2))]
    (+ low (* 256 high))))

(fn read-pixels [data at width height]
  "The set pixels of one character, as places `[x y]` from its top left corner."
  (let [pixels []]
    (for [y 0 (- height 1)]
      (for [x 0 (- width 1)]
        (let [column (math.floor (/ x column-width))
              row (data:byte (+ at (* column height) y 1))]
          (when (not= 0 (bit.band row (bit.rshift 0x80 (% x column-width))))
            (table.insert pixels [x y])))))
    pixels))

(fn read [data]
  "The font in `data`: its `:height`, and `:characters` by code, each with `:width` and `:pixels`."
  (let [height (read-u16 data height-at)
        first (data:byte (+ first-code-at 1))
        last (data:byte (+ last-code-at 1))]
    {: height
     :characters (faccumulate [characters {} code first last]
                   (let [entry (+ widths-at (* entry-size (- code first)))
                         width (read-u16 data entry)
                         pixels (read-pixels data (read-u16 data (+ entry 2)) width height)]
                     (set (. characters code) {: width : pixels})
                     characters))}))

{: read}
