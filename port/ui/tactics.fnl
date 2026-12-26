;; tactics.fnl -- The page of a team's tactics: its formation, who takes set pieces, and the pitch.

(local colors (require :ui.colors))
(local formations (require :sim.formations))
(local grid (require :ui.grid))
(local lineups (require :sim.lineup))
(local names (require :ui.names))
(local page (require :ui.page))
(local pitch (require :ui.pitch))
(local teams (require :sim.teams))

(local lineup-size 11)
(local title-area {:x 10 :y 5 :width 314 :height 50})
(local top-bar {:x 10 :y 65 :width 315 :height 31})
(local bottom-bar {:x 10 :y 445 :width 621 :height 31})
(local bottom-weights [4 1])
(local list-area {:x 10 :y 100 :width 315 :height 341})
(local list-margin 2)
(local list-rows 17)               ; half of one is free above the list, and half below
(local list-weights [3 1 15 3 3 3 3 4 3 1])
(local columns {:shirt 1 :cards 2 :name 3 :captain 4 :penalties 5 :corners 6 :free-kicks 7
                :status 8 :goals 9 :rating 10})
(local second-card-shift 2)

;; The numbers of the controls. Those that belong to a shirt count from the first one.
(local controls {:shirt 0 :name 16 :captain 32 :place 48 :on-pitch 79 :formation 95 :style 96
                 :rules 97 :undo 98 :done 99 :penalties 100 :corners 116 :free-kicks 132})
(local styles ["Passing Style" "Direct Style" "Long Ball Style"])
(local gone {:color colors.pale-gray :field :minute-off})
(local statuses {:replaced {:format "sub %d" :style gone}
                 :carried-off {:format "inj %d" :style gone}
                 :injured {:format "inj %d" :style gone} :sent-off {:format "off %d" :style gone}
                 :came-on {:format "on %d" :style {:color colors.gold :field :minute-on}}})

(fn list-cells []
  "For each shirt, the areas of its columns in the list."
  (let [across (grid.split (+ list-area.x list-margin) (- list-area.width (* 2 list-margin))
                           list-weights)
        down (grid.split-evenly (+ list-area.y list-margin)
                                (- list-area.height (* 2 list-margin)) list-rows)
        half (math.floor (/ (. down 1 :size) 2))]
    (fcollect [row 1 (- list-rows 1)]
      (icollect [_ column (ipairs across)]
        {:x column.start :width column.size
         :y (+ (. down row :start) half) :height (. down row :size)}))))

(fn add-shirt [sheet {: lineup : ours?} shirt area]
  "The box with the number of a shirt. During a match it is dragged to bring someone on."
  (let [background (if (<= shirt lineup-size) colors.blue colors.dark-blue)]
    (page.add-box sheet area background)
    (page.write-centered sheet area [(tostring shirt)]
                         {:size :small :color colors.cyan :on background})
    (when (and ours? lineup.entries (. lineup.club.shirts shirt))
      (page.add-control sheet (+ controls.shirt shirt -1) area background {:draggable? true}))))

(fn add-cards [sheet {: yellow-cards : red-card} {: x : y : width : height}]
  "The cards that a player was shown."
  (when (< 0 yellow-cards) (page.add-box sheet {: x : y : width : height} colors.soft-yellow))
  (when (< 0 red-card)
    (let [shift (if (= yellow-cards second-card-shift) second-card-shift 0)]
      (page.add-box sheet {:x (+ x shift) :y (+ y shift) : width : height} colors.bright-red))))

(fn add-name [sheet {: game : team : lineup : live-match} shirt area]
  "The name of a player, which leads to his page. The man of the match has a color of his own."
  (let [number (. lineup.club.shirts shirt)
        best? (and lineup.entries (= team live-match.best-team) (= shirt live-match.best-shirt))]
    (page.add-control sheet (+ controls.name shirt -1) area nil {:player number})
    (page.write-left sheet area (.. " " (names.describe (. game.players number)))
                     {:size :small :color (if best? colors.light-cyan
                                              (lineups.plays? lineup shirt) colors.silver
                                              colors.pale-gray)})))

(fn add-roles [sheet {: lineup : ours? : shootout?} shirt cells]
  "Which set pieces a player takes. Each mark can be dragged to anyone who plays."
  (let [{: club} lineup
        takers (lineups.list-penalty-takers club shootout?)
        add (fn [role marks]
              (let [area (. cells (. columns role))
                    ?mark (. marks shirt)]
                (when (and ours? (or ?mark (lineups.plays? lineup shirt)))
                  (page.add-control sheet (+ (. controls role) shirt -1) area nil
                                    {:draggable? true :resting? (= nil ?mark)}))
                (page.write-centered sheet area [(or ?mark "")]
                                     {:size :tiny :color colors.gold})))]
    (add :captain {club.captain "cpt"})
    (add :penalties (collect [i taker (ipairs takers)]
                      (values taker (if shootout? (.. "pn" i) "pen"))))
    (add :corners {club.corners "cnr"})
    (add :free-kicks {club.free-kicks "dfk"})))

(fn add-match-facts [sheet entry cells]
  "What a player did in the match so far."
  (let [?status (. statuses entry.status)
        write (fn [column text size color]
                (page.write-centered sheet (. cells column) [text] {: size : color}))]
    (when ?status
      (write columns.status (string.format ?status.format (. entry ?status.style.field)) :tiny
             ?status.style.color))
    (when (< 0 entry.goals) (write columns.goals (tostring entry.goals) :small colors.light-cyan))
    (when (< 0 entry.rating)
      (write columns.rating (tostring entry.rating) :tiny colors.soft-yellow))))

(fn add-list [sheet {: lineup &as tactics}]
  "Everyone who has a shirt."
  (page.add-shade sheet list-area)
  (let [rows (list-cells)]
    (for [shirt 1 lineup.shirt-count]
      (let [cells (. rows shirt)
            ?entry (when lineup.entries (. lineup.entries shirt))]
        (add-shirt sheet tactics shirt (. cells columns.shirt))
        (when (. lineup.club.shirts shirt)
          (when ?entry (add-cards sheet ?entry (. cells columns.cards)))
          (add-name sheet tactics shirt (. cells columns.name))
          (add-roles sheet tactics shirt cells)
          (when ?entry (add-match-facts sheet ?entry cells)))))))

(fn add-choice [sheet area text number]
  "A button that goes through several choices. Without a number it only shows the one that is made."
  (page.add-box sheet area colors.gray)
  (when number
    (page.add-control sheet number area colors.gray)
    (page.add-arrows sheet area colors.gray))
  (page.write-centered sheet area (page.split-rows text)
                       {:size :tiny :color colors.white :on colors.gray}))

(fn add-bars [sheet {: formation : style : ours? : next-match}]
  "The buttons above the list, and those at the bottom."
  (let [place (fn [strip part]
                {:x part.start :y strip.y :width part.size :height strip.height})
        [first second third] (grid.split-evenly top-bar.x top-bar.width 3)
        [left right] (grid.split bottom-bar.x bottom-bar.width bottom-weights)
        name (if formation (. formations formation :name) "Custom Formation")
        small {:size :tiny :background colors.gray}]
    (add-choice sheet (place top-bar first) name (when ours? controls.formation))
    (add-choice sheet (place top-bar second) (or (. styles style) "Custom Style")
                (when ours? controls.style))
    (page.add-button sheet (place top-bar third) ["Match" "Rules"]
                     {:number (when next-match controls.rules) :size :tiny :color colors.silver
                      :background colors.gray})
    (page.add-button sheet (place bottom-bar left) ["Done"]
                     {:number controls.done :size :large :color colors.white
                      :background colors.gray})
    (page.add-button sheet (place bottom-bar right) ["Undo" "Changes"]
                     {:number (when ours? controls.undo) :size small.size :color colors.white
                      :background small.background})))

(fn choose-colors [{: lineup : live-match : side}]
  "The colors of the title: those that the team wears in the match, or else its own."
  (let [{: club} lineup]
    (if (not lineup.entries) {:text club.home-text-color :background club.home-color}
        (= side :away) {:text live-match.away-text-color :background live-match.away-color}
        {:text live-match.home-text-color :background live-match.home-color})))

(fn draw [measure {: game : team : lineup &as tactics}]
  "The whole page. `tactics` has the `:game`; the number of the `:team`; whether it is `:ours?`, led
by the player; its `:lineup`; the numbers of the `:formation`, or nil for one of its own, and of
the `:style`; whether five are named for a `:shootout?`; the `:next-match`, if any; and the
`:live-match` that is played, with the team's `:side`."
  (let [sheet (page.make-page measure)]
    (page.add-title sheet lineup.club.english-short-name (choose-colors tactics) title-area)
    (add-bars sheet tactics)
    (add-list sheet tactics)
    (pitch.add sheet lineup game.players
               (when tactics.ours? {:place controls.place :player controls.on-pitch}))
    sheet))

{: controls : styles : draw}
