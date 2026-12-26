;; menu.fnl -- A page with a few large buttons to go on from.

(local colors (require :ui.colors))
(local page (require :ui.page))

(local space 4)                  ; between buttons
(local page-width 640)
(local middle 270)               ; of the rows, from the top
(local button-width 130)
(local bottom-bar {:x 10 :y 445 :width 621 :height 31})
(local done-control 99)
(local tall 110)                 ; the height of a button
(local low 80)                   ; and when there are more than eight

;; How many buttons each row has, by how many there are.
(local rows [[1] [2] [2 1] [2 2] [3 2] [3 3] [4 3] [4 4] [3 3 3] [3 4 3] [4 4 3] [4 4 4]])

(fn add-item [sheet {: number : text} area]
  "One of the buttons."
  (page.add-button sheet area (icollect [_ row (ipairs (page.split-rows text))]
                                (when (not= row "") row))
                   {: number :size :large :color colors.silver :background :glass}))

(fn draw [measure {: title : today : items}]
  "The whole page. Each of the `:items` has a `:text` and the `:number` of its control."
  (let [sheet (page.make-page measure)
        counts (. rows (length items))
        height (if (< 2 (length counts)) low tall)
        span (fn [size count] (- (* count (+ size space)) space))
        top (- middle (math.floor (/ (span height (length counts)) 2)))]
    (page.add-title sheet title)
    (page.add-subtitle sheet "Please Select")
    (when today (page.add-date sheet today))
    (var shown 0)
    (each [row count (ipairs counts)]
      (let [left (math.floor (/ (- page-width (span button-width count)) 2))]
        (for [i 1 count]
          (set shown (+ shown 1))
          (add-item sheet (. items shown)
                    {:x (+ left (* (- i 1) (+ button-width space)))
                     :y (+ top (* (- row 1) (+ height space))) :width button-width : height}))))
    (page.add-button sheet bottom-bar ["Done"] {:number done-control :size :large
                                                :color colors.white :background colors.gray})
    sheet))

{: done-control : draw}
