;; search.fnl -- The search for players: what to look for, and a list of who was found.

(local bar (require :ui.bar))
(local colors (require :ui.colors))
(local grid (require :ui.grid))
(local money (require :ui.money))
(local names (require :ui.names))
(local page (require :ui.page))
(local positions (require :sim.positions))
(local rating (require :ui.rating))
(local rules (require :sim.search))
(local teams (require :sim.teams))

(local rows 16)
(local list-area {:x 10 :y 124 :width 621 :height 287})
(local list-margin 2)
;; The mark of a scout, name, club, division, position, value, three numbers and the rating.
(local list-weights [3 30 21 21 12 12 6 6 6 9])
(local first-number 7)
(local left-bar {:x 0 :y 57 :height 21})
(local left-button-width 70)
(local right-bar {:right 639 :y 57 :height 21})
(local right-margin 30)
(local choice-bars [{:x 10 :y 90 :width 621 :height 31} {:x 10 :y 414 :width 621 :height 31}])
(local choices-per-bar 5)
(local league-scouts 3)

;; The numbers of the controls. Those of the lines and of the choices count from the first one.
(local controls {:reset 0 :search 1 :skills 2 :remove 3 :appoint 4 :player 10 :club 30
                 :previous 50 :next 51 :choice 70})

;; The buttons for the questions, in the order of `sim/search.fnl`; `:one-way?` has no arrows.
(local choices
       [{:any "Any Transfer Status" :for-sale "Transfer Listed" :for-loan "Listed For Loan"
         :free "Free Transfers" :out-of-contract "Out Of Contract"
         :last-season "Contract Ends This Season"}
        {:any "Any Position" :goalkeepers "Goalkeepers" :defenders "Defenders"
         :midfielders "Midfielders" :attackers "Attackers"}
        {:any "Right/Left or Centre" :central "Central" :right "Right " :left "Left Sided"}
        {:any "Any Age" :15-19 "Age 15-19 yrs" :15-24 "Age 15-24 yrs" :20-29 "Age 20-29 yrs"
         :25-29 "Age 25-29 yrs" :30+ "Age 30+ yrs"}
        {:any "Any Value" :free "No Fee" :25k "Value 0-25K" :50k "Value 0-50K"
         :100k "Value 0-100K" :250k "Value 0-250K" :500k "Value 0-500K" :1m "Value 0-1M"
         :2m "Value 0-2M" :5m "Value 0-5M"}
        {:domestic "Domestic Based" :european-union "EU Nationality" :abroad "Foreign Based"
         :interested-abroad "Interested Foreign Based"
         :home-players-abroad "Foreign Based Home Players" :anywhere "Based Anywhere"
         :home-players "Nationality" :league-scout-1 "Recommended By League Scout 1"
         :league-scout-2 "Recommended By League Scout 2"
         :league-scout-3 "Recommended By League Scout 3"
         :european-scout "Recommended By Euro Scout" :world-scout "Recommended By World Scout"}
        {:any "Including Unavailable" :available "Excluding Unavailable" :one-way? true}
        {:any "Including Injured" :fit "Excluding Injured" :one-way? true}
        {:value "Sorting By Value" :rating "Sorting By Av Rating" :form "Sorting By Form"
         :goals "Sorting By Goals" :assists "Sorting By Assists" :caps "Sorting By Caps"}
        {:any "Searching All Players" :typed "Searching For" :one-way? true}])

(fn get-team-colors [{: home-text-color : home-color}]
  "The colors of a title for a team."
  {:text home-text-color :background home-color})

(fn describe-choice [{: game : team : criteria : words} place]
  "The text of the button for the question at a place."
  (let [{: name} (. rules.questions place)
        answer (. criteria name)
        text (. choices place answer)]
    (case answer
      :home-players (.. text " " (. game.clubs (rules.get-home game team) :nationality))
      :typed (.. text " <" words ">")
      _ text)))

(fn add-choice [sheet {: criteria &as search} place]
  "A button that changes what to look for. It is bright if that is not the usual."
  (let [usual? (rules.usual? criteria (. rules.questions place :name))
        in-bar (% (- place 1) choices-per-bar)
        {: x : y : width : height} (. choice-bars (+ 1 (math.floor (/ (- place 1)
                                                                    choices-per-bar))))
        {: start : size} (. (grid.split-evenly x width choices-per-bar) (+ in-bar 1))
        area {:x start : y :width size : height}
        background (if usual? colors.gray colors.dark-gray)]
    (page.add-box sheet area background)
    (when (not (. choices place :one-way?)) (page.add-arrows sheet area background))
    (page.write-centered sheet area (icollect [_ row (ipairs (page.split-rows
                                                               (describe-choice search place)))]
                                      (when (not= row "") row))
                         {:size :tiny :on background
                          :color (if usual? colors.silver colors.soft-yellow)})
    (page.add-control sheet (+ controls.choice place -1) area background)))

(fn list-left-buttons [{: shortlist? : removing?}]
  "The buttons at the left above the list. The last one is white while it counts."
  (let [buttons [{:number controls.reset :text "Reset"} {:number controls.search :text "Search"}
                 {:number controls.skills :text "Skills"}]]
    (when shortlist?
      (table.insert buttons {:number controls.remove :text "Remove"
                             :color (when removing? colors.black)
                             :background (when removing? colors.white)}))
    buttons))

(fn add-left-bar [sheet search ?only]
  "Those buttons, or only the one with a number."
  (let [buttons (list-left-buttons search)
        {: x : y : height} left-bar
        places (grid.split-evenly x (+ 1 (* left-button-width (length buttons)))
                                  (length buttons))]
    (each [i {: number : text : color : background} (ipairs buttons)]
      (when (or (not ?only) (= ?only number))
        (let [{: start : size} (. places i)
              area {:x start : y :width size : height}]
          (page.add-button sheet area [text]
                           {:size :tiny :color (or color colors.white)
                            :background (or background colors.gray)})
          (page.add-control sheet number area colors.gray))))))

(fn add-right-bar [sheet {: game : team : criteria : funds}]
  "What a club can spend, and the button to replace the scout whose advice is shown."
  (let [buttons []
        weights []
        add (fn [text ?number]
              (table.insert buttons {:number ?number :texts [text] :size :tiny})
              (table.insert weights (+ right-margin (page.measure-text sheet text :tiny))))]
    (when (. rules.scouts criteria.place) (add "Re-Appoint" controls.appoint))
    (when (not (teams.national? game team))
      (add (.. "Budget : " (money.describe-price (money.round-down (math.max 0 funds))))))
    (when (< 0 (length buttons))
      (let [width (accumulate [sum 0 _ weight (ipairs weights)] (+ sum weight))
            {: right : y : height} right-bar]
        (bar.add sheet {:x (- right width) : y :width (+ width 1) : height} buttons weights)))))

(fn list-rows []
  "For each row of the list, with the heads above and the foot below it, the areas of its columns."
  (let [across (grid.split (+ list-area.x list-margin) (- list-area.width (* 2 list-margin))
                           list-weights)
        down (grid.split-evenly (+ list-area.y list-margin)
                                (- list-area.height (* 2 list-margin)) (+ rows 2))]
    (icollect [_ row (ipairs down)]
      (icollect [_ column (ipairs across)]
        {:x column.start :y row.start :width column.size :height row.size}))))

(fn add-mark [sheet area scout]
  "The sign that a scout recommends a player highly."
  (page.add-button sheet area ["H"]
                   {:size :tiny
                    :color (if (<= scout league-scouts) colors.soft-yellow colors.silver)
                    :background (if (<= scout league-scouts) colors.darkest-blue
                                    (= scout rules.scouts.european-scout) colors.red
                                    colors.dark-blue)}))

(fn describe-place [game number]
  "The division of a player's club if that is played, or else the country where he is."
  (let [{: club &as player} (. game.players number)]
    (if (and (teams.played? game club) (teams.real? game club))
        (. game.competitions (. game.clubs club :division) :short-name)
        (?. game.clubs (rules.get-base game player) :english-short-name))))

(fn add-player [sheet {: game : team : criteria} {: number : standing : marked? : value} row areas]
  "One player who was found. A click on his name or his club leads to its page."
  (let [player (. game.players number)
        season (rules.sum-season player)
        [mark-area name-area club-area place-area position-area value-area] areas
        write (fn [area text size color]
                (page.write-left sheet area (.. " " text) {: size : color}))]
    (when marked? (add-mark sheet mark-area (. rules.scouts criteria.place)))
    (page.add-control sheet (+ controls.player row -1) name-area nil {:player number})
    (write name-area (names.describe player) :small
           (case standing :unavailable colors.pale-gray :bid colors.soft-yellow _ colors.silver))
    (page.add-control sheet (+ controls.club row -1) club-area nil {:club player.club})
    (write club-area (. game.clubs player.club :english-short-name) :small colors.light-cyan)
    (write place-area (describe-place game number) :small colors.cyan)
    (write position-area (positions.describe player) :tiny colors.gold)
    (write value-area (money.describe-price value) :tiny colors.orange)
    (each [i name (ipairs [:games :goals :assists])]
      (let [count (. season name)]
        (write (. areas (+ first-number i -1)) (string.format "%2d" count) :tiny
               (if (= count 0) colors.dark-cyan colors.cyan))))
    (page.add-button sheet (. areas (length areas))
                     [(if season.rating (rating.describe season.rating) "----")]
                     {:size :tiny :color (if season.rating colors.cyan colors.black)
                      :background colors.dark-blue})))

(fn add-list [sheet {: criteria : players &as search}]
  "Those on the page, with heads above their numbers, and what a scout's sign means below."
  (page.add-shade sheet list-area)
  (let [areas (list-rows)
        foot (. areas (length areas))
        ?scout (. rules.scouts criteria.place)]
    (each [i text (ipairs ["Aps" "Gls" "Ast"])]
      (page.add-button sheet (. areas 1 (+ first-number i -1)) [text]
                       {:size :tiny :color colors.soft-yellow :background colors.gray}))
    (each [row player (ipairs players)]
      (add-player sheet search player row (. areas (+ row 1))))
    (when ?scout
      (add-mark sheet (. foot 1) ?scout)
      (page.write-left sheet (. foot 2) " Highly Recommended"
                       {:size :small :color colors.orange}))))

(fn draw [measure {: game : team : shortlist? : page-number : page-count &as search}]
  "The whole page. `search` has the `:game`; the number of the `:team`; whether it is the
`:shortlist?`, and then whether a click is `:removing?` players; the `:criteria` and `:words`; the
`:funds` of the team; the `:page-number` and `:page-count`; and the `:players` on this page, each
with the `:number`, the `:value`, whether a scout has `:marked?` him, and his `:standing`, which is
nil, `:unavailable`, or `:bid` if the team wants to buy him."
  (let [sheet (page.make-page measure)
        club (. game.clubs team)]
    (page.add-title sheet
                    (.. club.english-short-name (if shortlist? " Short List" " Player Search"))
                    (get-team-colors club))
    (page.add-date sheet game.today)
    (when (< 1 page-count) (page.add-page-count sheet page-number page-count))
    (add-left-bar sheet search)
    (add-right-bar sheet search)
    (add-list sheet search)
    (bar.add-bottom sheet controls.previous controls.next)
    (each [place (ipairs rules.questions)] (add-choice sheet search place))
    sheet))

(fn draw-choices [measure search places]
  "Only the buttons for the questions at these places."
  (let [sheet (page.make-page measure)]
    (each [_ place (ipairs places)] (add-choice sheet search place))
    sheet))

(fn draw-removing [measure search]
  "Only the button that changes what a click does."
  (let [sheet (page.make-page measure)]
    (add-left-bar sheet search controls.remove)
    sheet))

{: controls : rows : draw : draw-choices : draw-removing}
