;; transfers.fnl -- A list of transfers, with the buttons to turn its pages.

(local colors (require :ui.colors))
(local grid (require :ui.grid))
(local money (require :ui.money))
(local names (require :ui.names))
(local page (require :ui.page))

(local rows 12)
(local list-area {:x 20 :y 120 :width 601 :height 301})
(local list-margin 2)
(local list-weights [6 14 16 6])
(local top-bar {:x 0 :y 57 :height 21})
(local bottom-bar {:x 10 :y 445 :width 621 :height 31})
(local bottom-weights [1 3 1])
(local done-control 99)
(local first-player-control 10)
(local month-names ["January" "February" "March" "April" "May" "June" "July" "August" "September"
                    "October" "November" "December"])
(local without-fee {:loan "Loan" :free "Free" :player-manager "P/Mg"})

(fn describe-month [{: month : year}]
  "A month as a title, such as `March '98`."
  (string.format "%s '%02d" (. month-names month) (% year 100)))

(fn describe-season [season]
  "A season by the year that it began in, such as `1997/8`."
  (.. season "/" (% (+ season 1) 10)))

(fn describe-date [{: day : month : year}]
  "The day of a transfer."
  (string.format "%02d.%02d.%02d" day month (% year 100)))

(fn describe-fee [{: kind : by-tribunal : with-player &as transfer}]
  "What was paid. `T` is for a tribunal, and `px` for a player in exchange."
  (or (. without-fee kind)
      (.. (if (= 0 transfer.fee) "Free" (money.shorten transfer.fee)) (if by-tribunal "T" "")
          (if with-player " px" ""))))

(fn count-pages [transfers]
  "How many pages a list needs."
  (math.ceil (/ (length transfers) rows)))

(fn add-row [sheet game transfer describe-clubs number areas]
  "One transfer. A click on the name leads to the player."
  (let [[date-area player-area clubs-area fee-area] areas]
    (page.add-box sheet date-area colors.dark-blue)
    (page.write-centered sheet date-area [(describe-date transfer.date)]
                         {:size :small :color colors.cyan :on colors.dark-blue})
    (page.add-control sheet number player-area nil {:player transfer.player})
    (page.write-left sheet player-area
                     (.. " " (names.describe (. game.players transfer.player)))
                     {:size :large :color colors.silver})
    (page.write-left sheet clubs-area (.. " " (describe-clubs transfer))
                     {:size :medium :color colors.light-cyan})
    (page.write-left sheet fee-area (.. " " (describe-fee transfer))
                     {:size :medium :color colors.orange})))

(fn add-list [sheet game {: transfers : describe-clubs} page-number]
  "The transfers on one page of the list."
  (page.add-shade sheet list-area)
  (let [across (grid.split (+ list-area.x list-margin) (- list-area.width (* 2 list-margin))
                           list-weights)
        down (grid.split-evenly (+ list-area.y list-margin)
                                (- list-area.height (* 2 list-margin)) (+ rows 1))
        half-row (math.floor (/ (. down 1 :size) 2))]
    (for [row 1 rows]
      (let [?transfer (. transfers (+ row (* rows (- page-number 1))))
            {: start : size} (. down row)]
        (when ?transfer
          (add-row sheet game ?transfer describe-clubs (+ first-player-control row -1)
                   (icollect [_ column (ipairs across)]
                     {:x column.start :y (+ start half-row)
                      :width column.size :height size})))))))

(fn add-buttons [sheet area weights buttons]
  "Buttons next to each other, each with the number of its control."
  (each [i place (ipairs (grid.split area.x area.width weights))]
    (let [{: number : texts : size} (. buttons i)]
      (page.add-button sheet {:x place.start :y area.y :width place.size :height area.height} texts
                       {: number : size :color colors.white :background colors.gray}))))

(fn get-turning-controls [{: buttons}]
  "The numbers of the controls for the page before and the one after."
  (values (length buttons) (+ (length buttons) 1)))

(fn draw [measure game {: title : subtitle : colors : buttons : bar-width &as view} page-number]
  "The whole page. `view` has the `:title`, with its `:colors` if it is that of a team, and the
`:subtitle`; the texts of the `:buttons` above the list, which are `:bar-width` wide together; the
`:transfers`; and `:describe-clubs`, a function for what to say about the clubs of one."
  (let [sheet (page.make-page measure)
        page-count (count-pages view.transfers)
        (previous next) (get-turning-controls view)]
    (page.add-title sheet title colors)
    (page.add-subtitle sheet subtitle)
    (when game.today (page.add-date sheet game.today))
    (when (< 1 page-count) (page.add-page-count sheet page-number page-count))
    (when (< 0 (length buttons))
      (add-buttons sheet {:x top-bar.x :y top-bar.y :width bar-width :height top-bar.height}
               (icollect [_ _ (ipairs buttons)] 1)
               (icollect [i text (ipairs buttons)] {:number (- i 1) :texts [text] :size :tiny})))
    (add-list sheet game view page-number)
    (add-buttons sheet bottom-bar bottom-weights
             [{:number previous :texts ["Previous" "Screen"] :size :tiny}
              {:number done-control :texts ["Done"] :size :large}
              {:number next :texts ["Next" "Screen"] :size :tiny}])
    sheet))

{: done-control
 : describe-month
 : describe-season
 : count-pages
 : get-turning-controls
 : draw}
