;; drawing.fnl -- What the original draws, told as commands instead of pixels.
;;
;; The original draws everything on a hidden page with a few routines, and copies finished parts of
;; it to the screen. `install` calls `draw` with one table for each of these steps:
;;
;;     {:kind :fill :x :y :width :height :color}     colors are places in the palette
;;     {:kind :shade :x :y :width :height :color}    changes colors by an exclusive or
;;     {:kind :line :x :y :to-x :to-y :color :pattern}
;;     {:kind :text :x :y :text :font :color :narrowest}
;;     {:kind :keep :surface :x :y :width :height :block}    remember a part as `block`
;;     {:kind :put :surface :x :y :width :height :block}     put it back, there or elsewhere
;;     {:kind :put :surface :x :y :width :height :pixels}    a picture that was not drawn
;;     {:kind :show}                         copy the whole page to the screen
;;     {:kind :palette :colors}              the colors from now on: red, green and blue, 0 to 63
;;     {:kind :pointer :x :y :pixels :shape} the pointer: how it now looks on the screen, and alone
;;
;; `surface` is `:page` or `:screen`. Everything else goes to the page.

(local ffi (require :ffi))
(local unicorn (require :host.unicorn))
(local memory (require :host.memory))
(local layout (require :host.layout))
(local video (require :host.video))

(ffi.cdef "int memcmp(const void *one, const void *other, size_t size);")

(local fill-box 0x18C7C)
(local draw-line 0xBD728)
(local draw-text 0x1A68C)
(local keep-page 0x1B0F4)
(local keep-screen 0x1B1FC)
(local put-page 0x1B180)
(local put-screen 0x1B28C)

(local page (+ layout.slide 0xA47702))
(local page-block (- page 6))         ; the page itself starts like any other block
(local pointer-block (+ layout.slide 0xADFEE5))
(local pointer-shapes [(+ layout.slide 0xF41EC) (+ layout.slide 0xF42DE)])
(local pointer-choice (+ layout.slide 0xF43D0))
(local pointer-area 121)             ; 11 by 11 pixels, two bytes each; 0 lets the picture through
(local next-palette (+ layout.slide 0xA44C90))   ; the colors the page is meant for
(local color (+ layout.slide 0xADFE5C))
(local pen-x (+ layout.slide 0xADFE62))
(local pen-y (+ layout.slide 0xADFE64))
(local narrowest (+ layout.slide 0xADFE52))     ; no character takes less room than this
(local fill-mode (+ layout.slide 0xF41E2))
(local font (+ layout.slide 0xF41E4))
(local pattern (+ layout.slide 0xF6C48))        ; sixteen pixels of a line, the first one lowest

(local filled-box 3)                 ; 2 is an outline, which is made of lines
(local shading 4)
(local pixels-at 6)                  ; a block starts with its width, height and depth
(local pound-in-dos "\x9C")
(local pound-in-windows "\xA3")

(fn read-signed [cpu name]
  "The lower half of a register as a signed number."
  (let [value (% (unicorn.get cpu name) 0x10000)]
    (if (< value 0x8000) value (- value 0x10000))))

(fn read-argument [{: cpu :memory guest} number]
  "A signed 16-bit argument on the stack; the first is number 1."
  (memory.read-i16 guest (+ (unicorn.get cpu :esp) (* 4 number))))

(fn note-box [{: cpu :memory guest : draw &as machine}]
  "A filled or shaded box."
  (when (= filled-box (read-signed cpu :eax))
    (let [x (read-signed cpu :edx)
          y (read-signed cpu :ebx)]
      (draw {:kind (if (= shading (memory.read-u16 guest fill-mode)) :shade :fill)
             : x
             : y
             :width (+ 1 (- (read-signed cpu :ecx) x))
             :height (+ 1 (- (read-argument machine 1) y))
             :color (. guest.bytes color)}))))

(fn note-line [{: draw :memory guest &as machine}]
  "A line, whose ends are both drawn."
  (draw {:kind :line
         :x (read-argument machine 2)
         :y (read-argument machine 3)
         :to-x (read-argument machine 4)
         :to-y (read-argument machine 5)
         :color (% (read-argument machine 6) 0x100)
         :pattern (memory.read-u16 guest pattern)}))

(fn note-text [{: cpu : draw :memory guest}]
  "A text, in the alphabet of Windows 1252."
  (let [text (memory.read-text guest (unicorn.get cpu :eax))]
    (draw {:kind :text
           :x (memory.read-i16 guest pen-x)
           :y (memory.read-i16 guest pen-y)
           :text (pick-values 1 (text:gsub pound-in-dos pound-in-windows))
           :font (+ 1 (memory.read-u16 guest font))
           :color (. guest.bytes color)
           :narrowest (memory.read-i16 guest narrowest)})))

(fn copy-part [from x y width height]
  "The pixels of a part of the picture at `from`."
  (let [pixels (ffi.new "uint8_t[?]" (* width height))]
    (for [row 0 (- height 1)]
      (ffi.copy (+ pixels (* row width)) (+ from (* (+ y row) video.width) x) width))
    pixels))

(fn note-keeping [machine surface]
  "A part of a surface is kept in a block of the original's memory."
  (let [{: cpu : draw :memory guest} machine
        x (read-signed cpu :eax)
        y (read-signed cpu :edx)
        width (+ 1 (- (read-signed cpu :ebx) x))
        height (+ 1 (- (read-signed cpu :ecx) y))
        block (memory.read-u32 guest (+ 4 (unicorn.get cpu :esp)))]
    (when (= surface :screen) (video.copy-picture guest machine.kept.screen))
    (let [from (if (= surface :page) (+ guest.bytes page) machine.kept.screen)]
      (set (. machine.kept.blocks block)
           {: width : height :pixels (copy-part from x y width height)}))
    (draw {:kind :keep : surface : x : y : width : height : block})))

(fn same-as-kept? [{: kept :memory guest} block width height]
  "Does this block still hold what was kept in it?"
  (let [?kept (. kept.blocks block)]
    (and ?kept (= ?kept.width width) (= ?kept.height height)
         (= 0 (ffi.C.memcmp ?kept.pixels (+ guest.bytes block pixels-at) (* width height))))))

(fn note-palette [{: draw : kept :memory guest}]
  "Tell the colors if they are not the ones told last."
  (let [colors (+ guest.bytes next-palette)]
    (when (not= 0 (ffi.C.memcmp kept.palette colors video.palette-size))
      (ffi.copy kept.palette colors video.palette-size)
      (draw {:kind :palette :colors (ffi.string colors video.palette-size)}))))

(fn read-pointer-shape [guest]
  "The pixels of the pointer alone, one byte each."
  (let [shape (. pointer-shapes (if (= 0 (. guest.bytes pointer-choice)) 1 2))]
    (table.concat (fcollect [i 0 (- pointer-area 1)]
                    (string.char (. guest.bytes (+ shape (* 2 i))))))))

(fn note-putting [machine surface]
  "A block is put on a surface."
  (let [{: cpu : draw :memory guest} machine
        block (unicorn.get cpu :ebx)
        width (memory.read-u16 guest block)
        height (memory.read-u16 guest (+ block 2))
        command {:kind :put : surface : width : height
                 :x (read-signed cpu :eax)
                 :y (read-signed cpu :edx)}]
    (if (= block page-block) (set command.kind :show)
        (same-as-kept? machine block width height) (set command.block block)
        (set command.pixels (memory.read-string guest (+ block pixels-at) (* width height))))
    (when (= block pointer-block)
      (set command.kind :pointer)
      (set command.shape (read-pointer-shape guest)))
    (draw command)))

(fn draw-all [{: draw : kept :memory guest &as machine}]
  "Draw both surfaces as they are, for whoever starts to follow in the middle."
  (video.copy-picture guest kept.screen)
  (note-palette machine)
  (each [surface from (pairs {:page (+ guest.bytes page) :screen kept.screen})]
    (draw {:kind :put : surface :x 0 :y 0 :width video.width :height video.height
           :pixels (ffi.string from video.picture-size)})))

(fn install [machine draw add-hook]
  "Call `draw` with each command from now on. `add-hook` connects a function to a listing address."
  (set machine.draw draw)
  (set machine.kept {:blocks {} :screen (ffi.new "uint8_t[?]" video.picture-size)
                     :palette (ffi.new "uint8_t[?]" video.palette-size)})
  (each [address note (pairs {fill-box note-box draw-line note-line draw-text note-text})]
    (add-hook address (fn [] (note machine))))
  (each [address surface (pairs {keep-page :page keep-screen :screen})]
    (add-hook address (fn [] (note-keeping machine surface))))
  (each [address surface (pairs {put-page :page put-screen :screen})]
    (add-hook address (fn []
                        (note-palette machine)
                        (note-putting machine surface)))))

{: install : draw-all}
