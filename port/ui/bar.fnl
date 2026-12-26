;; bar.fnl -- Rows of buttons, such as those at the bottom of most pages.

(local colors (require :ui.colors))
(local grid (require :ui.grid))
(local page (require :ui.page))

(local bottom-area {:x 10 :y 445 :width 621 :height 31})
(local bottom-weights [1 3 1])
(local done-control 99)

(fn add [sheet area buttons ?weights]
  "Buttons next to each other. Each has the `:number` of its control, if it can be pressed, its
`:texts`, their `:size`, and if they are not white on gray, a `:color` and a `:background`. They are
as wide as their weights, or all the same."
  (each [i place (ipairs (if ?weights (grid.split area.x area.width ?weights)
                             (grid.split-evenly area.x area.width (length buttons))))]
    (let [{: number : texts : size : color : background} (. buttons i)]
      (page.add-button sheet {:x place.start :y area.y :width place.size :height area.height} texts
                       {: number : size :color (or color colors.white)
                        :background (or background colors.gray)}))))

(fn add-done [sheet]
  "The button to leave a page."
  (add sheet bottom-area [{:number done-control :texts ["Done"] :size :large}]))

(fn add-bottom [sheet previous next]
  "The same between two buttons to turn the pages, which have these numbers."
  (add sheet bottom-area [{:number previous :texts ["Previous" "Screen"] :size :tiny}
                          {:number done-control :texts ["Done"] :size :large}
                          {:number next :texts ["Next" "Screen"] :size :tiny}]
       bottom-weights))

{: done-control : add : add-done : add-bottom}
