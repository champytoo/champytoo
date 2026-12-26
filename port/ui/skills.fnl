;; skills.fnl -- How much of each skill a search is for.

(local bar (require :ui.bar))
(local colors (require :ui.colors))
(local grid (require :ui.grid))
(local page (require :ui.page))
(local rules (require :sim.skills))

(local reset-area {:x 0 :y 57 :width 101 :height 21})
(local reset-control 0)
(local first-control 1)          ; of four in each row: less and more for the least, and the most
(local list-area {:x 10 :y 90 :width 621 :height 351})
(local head-weights [8 6 6])
(local row-weights [8 1 4 1 1 4 1])
(local titles {:adaptability "Adaptability" :aggression "Aggression" :creativity "Creativity"
               :determination "Determination" :dribbling "Dribbling" :flair "Flair"
               :heading "Heading/Aerial Ability" :influence "Influence"
               :injury-proneness "Injury Proneness" :off-the-ball "Off The Ball"
               :pace "Pace/Rushing Out" :passing "Passing" :positioning "Positioning"
               :set-pieces "Set Pieces" :shooting "Shooting" :stamina "Stamina"
               :strength "Strength" :tackling "Tackling/Shot Stopping" :technique "Technique"})

(fn list-areas [row weights]
  "The areas in a row of the list; the first one has the heads."
  (let [{: start : size} (. (grid.split-evenly list-area.y list-area.height
                                               (+ 1 (length rules.skills))) row)]
    (icollect [_ column (ipairs (grid.split list-area.x list-area.width weights))]
      {:x column.start :y start :width column.size :height size})))

(fn add-panel [sheet {: x : y : width : height}]
  "A dim area with a little room to the next one."
  (page.add-shade sheet {: x : y :width (- width 1) :height (- height 1)}))

(fn add-number [sheet place skills side anew?]
  "The least or the most of the skill at a place of the list, or that number `anew?`."
  (let [{: name} (. rules.skills place)
        [_ _ least-area _ _ most-area] (list-areas (+ place 1) row-weights)
        area (case side :least least-area :most most-area)
        kept (+ (* 2 (- place 1)) (if (= side :least) 0 1))]
    (if anew? (page.put-back sheet area kept)
        (do (add-panel sheet area)
            (page.keep-area sheet area kept)))
    (page.write-centered sheet area [(tostring (. skills name side))]
                         {:size :small :color colors.silver :on (when (not anew?) :shade)})))

(fn add-skill [sheet place skills]
  "The row of a skill, with the buttons to change its limits."
  (let [areas (list-areas (+ place 1) row-weights)
        first (+ first-control (* 4 (- place 1)))]
    (add-panel sheet (. areas 1))
    (page.write-left sheet (. areas 1) (.. "  " (. titles (. rules.skills place :name)))
                     {:size :small :color colors.gold :on :shade})
    (each [i [column sign] (ipairs [[2 "-"] [4 "+"] [5 "-"] [7 "+"]])]
      (page.add-button sheet (. areas column) [sign]
                       {:number (+ first i -1) :size :small :color colors.cyan
                        :background colors.dark-blue}))
    (add-number sheet place skills :least)
    (add-number sheet place skills :most)))

(fn draw [measure game team skills]
  "The whole page, for the search of a team. `skills` has the limits by the name of each skill."
  (let [sheet (page.make-page measure)
        club (. game.clubs team)
        heads (list-areas 1 head-weights)]
    (page.add-title sheet (.. club.english-short-name " Search Attributes")
                    {:text club.home-text-color :background club.home-color})
    (page.add-date sheet game.today)
    (bar.add sheet reset-area [{:number reset-control :texts ["Reset"] :size :tiny}])
    (add-panel sheet (. heads 1))
    (each [i text (ipairs ["Minimum Value" "Maximum Value"])]
      (page.add-button sheet (. heads (+ i 1)) [text]
                       {:size :tiny :color colors.silver :background colors.gray}))
    (each [place (ipairs rules.skills)] (add-skill sheet place skills))
    (bar.add-done sheet)
    sheet))

(fn find-change [control]
  "What a button changes: the place of the skill, its `:least` or `:most`, and the step."
  (let [index (- control first-control)
        inside (% index 4)]
    (values (+ 1 (math.floor (/ index 4))) (if (< inside 2) :least :most)
            (if (= 0 (% inside 2)) -1 1))))

(fn draw-number [measure place skills side]
  "Only the number that was changed."
  (let [sheet (page.make-page measure)]
    (add-number sheet place skills side true)
    sheet))

{: reset-control : draw : draw-number : find-change}
