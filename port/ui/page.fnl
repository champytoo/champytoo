;; page.fnl -- Put a page together from boxes, buttons and texts.
;;
;; A page is `{:steps :controls}`. The steps, in order, are commands as `host/drawing.fnl` has them,
;; but with texts in UTF-8. The controls are what can be clicked: their area, and a number that
;; tells them apart.

(local colors (require :ui.colors))

;; The sizes of letters: `number` is that of the font, `rise` the room above its capitals, `height`
;; that of the capitals, `gap` what is between two rows, and `shadow` how far that falls.
(local sizes {:title {:number 7 :rise 9 :height 17 :gap 4 :shadow 4}
              :subtitle {:number 6 :rise 9 :height 17 :gap 4 :shadow 4}
              :large {:number 4 :rise 5 :height 14 :gap 3 :shadow 2}
              :medium {:number 3 :rise 4 :height 12 :gap 2 :shadow 2}
              :small {:number 2 :rise 3 :height 10 :gap 2 :shadow 2}
              :tiny {:number 1 :rise 2 :height 9 :gap 2 :shadow 2}})

(local title-area {:x 0 :y 5 :width 640 :height 50})
(local subtitle-area {:x 0 :y 75 :width 640 :height 30})
(local glass-edges colors.dark-blue)       ; what the edges of a box of glass are made from
(local date-area {:x 555 :y 0 :width 80 :height 18})
(local count-area {:x 5 :y 0 :height 18})
(local count-margin 20)
(local arrow-margin 6)           ; above and below
(local arrow-width 6)
(local far-shadow 4)              ; of the largest letters
(local solid 0xFFFF)             ; the pattern of a line without gaps

(fn make-page [measure]
  "An empty page. `measure` returns how wide a text is in the font with a number."
  {: measure :steps [] :controls []})

(fn measure-text [page text size]
  "How wide a text is in letters of a size."
  (page.measure text (. sizes size :number)))

(fn add-fill [page x y right bottom color]
  "Fill a rectangle; `right` and `bottom` are still in it."
  (table.insert page.steps {:kind :fill : x : y :width (+ 1 (- right x))
                            :height (+ 1 (- bottom y)) : color}))

(fn add-line [page x y to-x to-y color]
  "Draw a line, with both of its ends."
  (table.insert page.steps {:kind :line : x : y : to-x : to-y : color :pattern solid}))

(fn add-picture [page name x y]
  "Show one of the game's own pictures."
  (table.insert page.steps {:kind :picture : name : x : y}))

(fn add-shade [page {: x : y : width : height}]
  "Dim a part of the photo, so that text can be read on it."
  (table.insert page.steps {:kind :shade : x : y : width : height}))

(fn keep-area [page area number]
  "Remember under a number how an area looks now, for `put-back`."
  (table.insert page.steps {:kind :keep : number :x area.x :y area.y :width area.width
                            :height area.height}))

(fn put-back [page area number]
  "Let the area with this number look as it was remembered, to write something else on it."
  (table.insert page.steps {:kind :put-back : number :x area.x :y area.y :width area.width
                            :height area.height}))

(fn add-box [page {: x : y : width : height} color]
  "A raised box: black around it, light from the top left, and a shadow two pixels wide. The photo
can be seen through one whose color is `:glass`."
  (let [(left top) (values (+ x 1) (+ y 1))
        (right bottom) (values (+ x width -1) (+ y height -2))
        glass? (= color :glass)
        edges (if glass? glass-edges color)
        (light shadow) (values (colors.lighten edges 2) (colors.darken edges 2))]
    (if glass? (add-shade page {: x : y :width (+ width 1) : height})
        (add-fill page left top right bottom color))
    (add-line page left bottom left top light)
    (add-line page left top right top light)
    (add-line page right top right bottom shadow)
    (add-line page right bottom left bottom shadow)
    (add-line page (- right 1) (+ top 1) (- right 1) (- bottom 1) shadow)
    (add-line page (- right 1) (- bottom 1) (+ left 1) (- bottom 1) shadow)
    (add-line page left y right y colors.black)
    (add-line page (+ right 1) top (+ right 1) bottom colors.black)
    (add-line page right (+ bottom 1) left (+ bottom 1) colors.black)
    (add-line page x bottom x top colors.black)))

(fn fit [page text number width]
  "The text, or if it is too wide as much of it as fits before a full stop."
  (var fitting text)
  (while (< width (page.measure fitting number))
    (set fitting (.. (fitting:gsub "%.$" "") ""))
    (set fitting (.. (fitting:gsub "[^\x80-\xBF][\x80-\xBF]*$" "") ".")))
  fitting)

(fn halve [number]
  "Half of it without the fraction, toward 0."
  (if (< number 0) (math.ceil (/ number 2)) (math.floor (/ number 2))))

(fn add-text [page x y text {: size : color :on ?background}]
  "Write a text, with its shadow. `:on` is the color of the box that it is in, if it is in one, or
`:shade` in an area of its own that is only dim."
  (let [{: number : shadow} (. sizes size)
        add (fn [x y color]
              (table.insert page.steps {:kind :text : x : y : text :font number : color}))]
    (when (not= text "")
      (when (and (not= color colors.black) (not= ?background colors.black))
        (add (+ x shadow) (+ y shadow)
             (if (= ?background :shade) colors.photo-black
                 ?background (colors.darken ?background (if (= shadow far-shadow) 1 2))
                 colors.black)))
      (add x y color))))

(fn find-row [{: y : height} size row count]
  "Where to write the row numbered `row` of `count` in an area, which are centered together."
  (let [letters (. sizes size)
        needed (+ (* count letters.height) (* (- count 1) letters.gap))]
    (+ (- y letters.rise) (halve (- height needed)) (* (- row 1) (+ letters.height letters.gap)))))

(fn write-left [page area text style]
  "Write at the left edge of an area."
  (let [{: number} (. sizes style.size)]
    (add-text page (+ area.x 2) (find-row area style.size 1 1)
              (fit page text number area.width) style)))

(fn write-row [page area text row count style]
  "Write the row numbered `row` of `count` that are together in the middle of an area."
  (let [{: number} (. sizes style.size)
        fitting (fit page text number area.width)
        x (+ area.x (halve (- area.width (page.measure fitting number))))]
    (add-text page x (find-row area style.size row count) fitting style)))

(fn write-centered [page area texts style]
  "Write one or two rows in the middle of an area."
  (each [row text (ipairs texts)] (write-row page area text row (length texts) style)))

(fn add-control [page number {: x : y : width : height} ?color ?extra]
  "Let an area be clicked. `?color` is that of its box. `?extra` has the `:club` or `:player` whose
page it opens, `:draggable?`, or `:resting?` if it counts only while something is dragged."
  (let [control {: number : x : y : width : height :color ?color}]
    (each [name value (pairs (or ?extra {}))] (set (. control name) value))
    (table.insert page.controls control)))

(fn add-button [page area texts {: number : size : color : background}]
  "A box with one or two rows of text. Without a number it cannot be pressed."
  (add-box page area background)
  (write-centered page area texts
                  {: size : color :on (when (not= background :glass) background)})
  (when number (add-control page number area background)))

(fn add-arrows [page {: x : y : width : height} background]
  "Show that a click on either half of a button leads the other way."
  (let [(top bottom) (values (+ y arrow-margin) (+ y height (- arrow-margin) -1))
        middle (+ y (halve height))]
    (each [i color (ipairs [(colors.lighten background 1) (colors.darken background 2)])]
      (let [left (+ x 3 i)
            right (- (+ x width) 4 i)]
        (add-line page (+ left arrow-width) top left middle color)
        (add-line page left middle (+ left arrow-width) bottom color)
        (add-line page (- right arrow-width) top right middle color)
        (add-line page right middle (- right arrow-width) bottom color)))))

(fn split-rows [text]
  "A text in two rows, at the space that is nearest to its middle."
  (let [half (math.floor (/ (length text) 2))
        space? (fn [offset] (= " " (text:sub (+ offset 1) (+ offset 1))))
        ?break (faccumulate [?found nil step 0 half &until ?found]
                 (if (space? (- half step)) (- half step)
                     (space? (+ half step)) (+ half step)))]
    (if ?break [(text:sub 1 ?break) (text:sub (+ ?break 2))] [text ""])))

(fn add-title [page text ?colors ?area]
  "The broad band with the name of the page, if wanted in the colors of a team, or elsewhere."
  (let [{:text color : background} (or ?colors {:text colors.yellow
                                                :background colors.dark-green})
        area (or ?area title-area)]
    (add-box page area background)
    (write-centered page area [text] {:size :title : color :on background})))

(fn add-subtitle [page text]
  "A second title below the band."
  (write-centered page subtitle-area [text] {:size :subtitle :color colors.white}))

(fn add-note [page area text]
  "A small box at the upper edge."
  (add-box page area colors.light-gray)
  (write-centered page area [text] {:size :tiny :color colors.black :on colors.light-gray}))

(fn add-date [page {: weekday : day : month : year}]
  "Today's date."
  (let [text (string.format "%s %d.%d.%02d" weekday day month (% year 100))]
    (add-note page date-area text)))

(fn add-page-count [page number count]
  "Which one of several pages this is."
  (let [text (string.format "Page %d of %d" number count)
        width (+ count-margin (page.measure text sizes.tiny.number))
        {: x : y : height} count-area]
    (add-note page {: x : y : width : height} text)))

{: make-page
 : measure-text
 : add-line
 : add-picture
 : add-shade
 : keep-area
 : put-back
 : add-box
 : write-left
 : write-row
 : write-centered
 : add-control
 : add-button
 : add-arrows
 : split-rows
 : add-title
 : add-subtitle
 : add-date
 : add-page-count}
