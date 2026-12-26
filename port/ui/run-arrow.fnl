;; run-arrow.fnl -- A dashed line from a player to where he runs, with a cross at its end.
;;
;; It goes from the middle of one area to that of another, and ends where it reaches the edge.

(local colors (require :ui.colors))
(local page (require :ui.page))

(local margin 4)                ; between a player and his line
(local aside 3)                 ; two lines up and down the same column stay apart
(local dash {:period 10 :length 6})
(local cross-size 2)
(local slope-scale 100)         ; the original counts slopes in hundredths

(fn truncate [number]
  "Without its fraction."
  (if (< number 0) (math.ceil number) (math.floor number)))

(fn get-edges [{: x : y : width : height}]
  "The first and last pixel of an area each way, and its middle."
  {:left x :top y :right (+ x width -1) :bottom (+ y height -1)
   :x (+ x (truncate (/ width 2))) :y (+ y (truncate (/ height 2)))})

(fn find-ends [start target]
  "Where the line begins, and where it would end, as `x y to-x to-y`."
  (var (x y to-x to-y) (values start.x start.y target.x target.y))
  (let [(above below) (values (- start.top margin) (+ start.bottom margin))]
    (if (and (= to-y y) (< x to-x)) (set (y to-y) (values above above))
        (and (= to-y y) (< to-x x)) (set (y to-y) (values below below))
        (< to-y y) (set y above)
        (< y to-y) (set y below)))
  (when (= to-x x)
    (let [shift (if (< to-y y) (- aside) (< y to-y) aside 0)]
      (set (x to-x) (values (+ x shift) (+ to-x shift)))))
  (values x y to-x to-y))

(fn add-dot [sheet x y distance]
  "One pixel of the line, if it is not in a gap. `distance` is that from the start."
  (when (< (% distance dash.period) dash.length)
    (page.add-line sheet x y x y colors.green)))

(fn follow-straight [sheet x y to-x to-y target]
  "Draw a line along one axis, and return where it ends."
  (var (at-x at-y done?) (values x y false))
  (while (not done?)
    (if (= to-x x) (set at-y (+ at-y (if (< y to-y) 1 -1)))
        (set at-x (+ at-x (if (< x to-x) 1 -1))))
    (add-dot sheet at-x at-y (+ (math.abs (- at-x x)) (math.abs (- at-y y))))
    (set done? (if (= to-x x) (<= (- target.top margin) at-y (+ target.bottom margin))
                   (= at-x to-x))))
  (values at-x at-y))

(fn follow-slope [sheet x y to-x to-y target]
  "Draw a line in any other direction, and return where it ends."
  (let [slope (truncate (/ (* slope-scale (- to-y y)) (- to-x x)))
        rise (fn [at] (truncate (/ (* slope at) slope-scale)))
        (step-x step-y) (values (if (< x to-x) 1 -1) (if (< y to-y) 1 -1))]
    (var (at-x at-y done?) (values x y false))
    (while (not done?)
      (set at-x (+ at-x step-x))
      (let [level (- (+ y (rise at-x)) (rise x))
            add (fn []
                  (add-dot sheet at-x at-y
                           (truncate (math.sqrt (+ (^ (- at-x x) 2) (^ (- at-y y) 2))))))]
        (when (= at-y level) (add))
        (while (not= at-y level)
          (set at-y (+ at-y step-y))
          (add)))
      (set done? (and (<= (- target.left margin) at-x (- target.right margin))
                      (<= (- target.top margin) at-y (+ target.bottom margin)))))
    (values at-x at-y)))

(fn add [sheet from to]
  "Draw the line from one area to another."
  (let [target (get-edges to)
        (x y to-x to-y) (find-ends (get-edges from) target)
        straight? (or (= x to-x) (= y to-y))]
    (when (not (and (= x to-x) (= y to-y)))
      (let [follow (if straight? follow-straight follow-slope)
            (end-x end-y) (follow sheet x y to-x to-y target)
            (left right) (values (- end-x cross-size) (+ end-x cross-size))
            (top bottom) (values (- end-y cross-size) (+ end-y cross-size))]
        (page.add-line sheet left bottom right top colors.gold)
        (page.add-line sheet left top right bottom colors.gold)))))

{: add}
