;; pitch.fnl -- The picture of the pitch, with each player at his place and an arrow to his run.
;;
;; `formations.fnl` explains the places. If the middle of a line is free, the four others share it.

(local colors (require :ui.colors))
(local grid (require :ui.grid))
(local lineups (require :sim.lineup))
(local names (require :ui.names))
(local page (require :ui.page))
(local run-arrow (require :ui.run-arrow))

(local corner {:x 328 :y 10})
(local size {:width 303 :height 431})
(local row-count 18)
(local line-size 5)
(local middle 3)
(local first-rows [15 13 10 7 4 1])      ; of each line of places, from the back
(local last-row 16)                      ; of the line at the back
(local goal {:column 3 :row 17 :margin 8})
(local line-margin 15)
(local most-height 25)
(local even [1 1 1 1 1])
(local without-middle [1 1 0 1 1])
(local place-count 30)

(fn find-line [place]
  "Which line a place is in, from the back, and which of its five it is."
  (values (+ 1 (math.floor (/ (- place 1) line-size))) (+ 1 (% (- place 1) line-size))))

(fn halve [number]
  "Half of it, without the fraction."
  (math.floor (/ number 2)))

(fn find-goal-area [columns rows]
  "The area of the goalkeeper."
  (let [column (. columns goal.column)
        [first second] [(. rows goal.row) (. rows (+ goal.row 1))]]
    {:x column.start :y (+ first.start goal.margin)
     :width column.size :height (+ first.size second.size)}))

(fn find-line-area [place columns rows]
  "The area of a place on the field: from the middle of its first row to the next line."
  (let [(line column) (find-line place)
        first (. first-rows line)
        half (halve (. rows first :size))
        ?next (. first-rows (- line 1))
        height (faccumulate [sum half row (+ first 1) (if ?next (- ?next 1) last-row)]
                 (+ sum (. rows row :size)))]
    {:x (. columns column :start) :y (+ (. rows first :start) half line-margin)
     :width (. columns column :size)
     :height (if ?next (+ height (halve (. rows ?next :size))) height)}))

(fn find-area [place weights]
  "The area of a place, with the columns shared out by `weights`."
  (let [columns (grid.split corner.x size.width weights)
        rows (grid.split-evenly corner.y size.height row-count)]
    (if (= place 0) (find-goal-area columns rows) (find-line-area place columns rows))))

(fn shrink [{: x : y : width : height}]
  "The part of an area that a player takes up: no higher than two rows of text."
  (let [steps (math.max 0 (math.ceil (/ (- height most-height) 2)))]
    {: x :y (+ y steps) : width :height (- height (* 2 steps))}))

(fn choose-weights [lineup place]
  "How the line of a place is shared out. Only every other line closes up around a free middle."
  (let [(line column) (find-line place)
        center (+ (* (- line 1) line-size) middle)]
    (if (and (< 0 place) (= 0 (% line 2)) (not= column middle)
             (not (lineups.someone-at? lineup center)))
        without-middle
        even)))

(fn add-run [sheet {: club &as lineup} shirt]
  "An arrow from a player to where he runs."
  (let [(place run) (values (. club.places shirt) (. club.runs shirt))
        weights (choose-weights lineup place)
        (_ column) (find-line run)]
    (when (not= place run)
      (run-arrow.add sheet (shrink (find-area place weights))
                     (shrink (find-area run (if (or (= run 0) (= column middle)) even weights)))))))

(fn add-player [sheet {: club &as lineup} players shirt ?control]
  "The number and the name of a player at his place; a number for the control lets him be dragged."
  (let [place (. club.places shirt)
        area (shrink (find-area place (choose-weights lineup place)))
        player (. players (. club.shirts shirt))
        name (names.describe-wearer lineup players shirt)]
    (when ?control (page.add-control sheet ?control area nil {:draggable? true}))
    (page.write-row sheet area (tostring shirt) 1 2 {:size :tiny :color colors.soft-yellow})
    (page.write-row sheet area name 2 2
                    {:size :tiny
                     :color (if (= 0 player.days-injured) colors.silver colors.pale-gray)})))

(fn add [sheet lineup players ?controls]
  "The pitch and the players. `?controls` has the first number of the controls for the `:place`
where a player is dropped, and for the `:player` himself."
  (page.add-picture sheet :pitch corner.x corner.y)
  (when ?controls
    (for [place 0 place-count]
      (page.add-control sheet (+ ?controls.place place) (find-area place even) nil
                        {:resting? true})))
  (let [playing (fcollect [shirt 1 lineup.shirt-count]
                  (when (lineups.plays? lineup shirt) shirt))]
    (each [_ shirt (ipairs playing)] (add-run sheet lineup shirt))
    (each [_ shirt (ipairs playing)]
      (add-player sheet lineup players shirt
                  (when ?controls (+ ?controls.player shirt -1))))))

{: add}
