;; squad.fnl -- The page of a team: its players, their shirts, and the ways to its other pages.

(local availability (require :sim.availability))
(local colors (require :ui.colors))
(local grid (require :ui.grid))
(local money (require :ui.money))
(local page (require :ui.page))
(local positions (require :sim.positions))
(local rules (require :sim.squad))
(local teams (require :sim.teams))

(local rows 16)
(local shirt-count 16)
(local lineup-size 11)
(local list-area {:x 10 :y 99 :width 589 :height 312})
(local list-margin 2)
(local list-weights [10 7 48 24 10 7 48 24])    ; number, notice, name and fact, twice
(local shirts-area {:x 602 :y 99 :width 29 :height 312})
(local top-bar {:x 10 :y 65 :width 621 :height 31})
(local bottom-bar {:x 10 :y 414 :width 621 :height 31})
(local done-bar {:x 10 :y 445 :width 621 :height 31})
(local print-area {:x 0 :y 0 :width 71 :height 21})
(local apply-area {:x 570 :y 40 :width 70 :height 21})

;; The numbers of the controls. Those for a player's number and name count from the first one.
(local controls {:shirt-box 0 :name 32 :shirt 64 :topic 80 :general 81 :related 82 :tactics 83
                 :competition 84 :opposition 85 :meeting 86 :last-match 87 :fixtures 88
                 :tables 89 :print 90 :apply 91 :reserves 92 :done 99})

;; What the list can tell of each player, in the order of the clicks. Where there is nothing to
;; tell, `:dash?` shows a dash.
(local morale-levels ["Very Low" "Low" "Ok" "Good" "Very Good" "Superb"])
(local form-levels ["Very Poor" "Poor" "Average" "Good" "Very Good" "Superb"])
(local topics
       [{:topic :positions :title "Playing Positions"}
        {:topic :condition :title "Physical Condition" :dash? true
         :describe (fn [value] (string.format "%d%%" value))}
        {:topic :morale :title "Morale Level"
         :describe (fn [value] (. morale-levels (+ value 1)))}
        {:topic :form :title "Player Form" :describe (fn [value] (. form-levels (+ value 1)))}
        {:topic :ratings :title "Average Ratings" :dash? true
         :describe (fn [value]
                     (string.format "%d.%02d" (math.floor (/ value 100)) (% value 100)))}
        {:topic :goals :title "Goals Scored" :dash? true}
        {:topic :assists :title "Goal Assists" :dash? true}
        {:topic :best-man :title "Man Of Match Awards" :dash? true}
        {:topic :discipline :title "Disciplinary Points" :dash? true}
        {:topic :contracts :title "Contract Ends" :dash? true}
        {:topic :wages :title "Weekly Wage" :dash? true :describe money.describe}
        {:topic :value :title "Estimated Value"
         :describe (fn [value] (if (= value 0) "Free" (money.shorten value)))}])

;; What to know about a player before the next match: a few letters, and their colors.
(local alarm {:background colors.red :color colors.white})
(local ruling {:background colors.dark-blue :color colors.white})
(local rumor {:background colors.dark-gray :color colors.soft-yellow})
(local notices {:no-permit ["Wp" alarm] :injured ["Inj" alarm] :suspended ["Sus" alarm]
                :with-country ["Int" {:background colors.light-blue :color colors.black}]
                :needed-by-club ["Clu" alarm]
                :cup-tied ["Cup" ruling] :just-moved ["Trd" ruling] :foreign ["Fgn" ruling]
                :bid ["Bid" rumor] :wanted ["Wnt" rumor] :for-sale ["Lst" rumor]
                :wants-to-leave ["Req" rumor] :for-loan ["Loa" rumor]
                :contract-ends ["Ctr" rumor] :unhappy ["Unh" rumor]})

(fn get-area [across down]
  "Where a column and a row meet."
  {:x across.start :y down.start :width across.size :height down.size})

(fn count-left [count]
  "How many of so many players are in the left half of the list."
  (math.ceil (/ count 2)))

(fn list-rows [count]
  "For each player, the areas of the number, the notice, the name and the fact about him."
  (let [across (grid.split (+ list-area.x list-margin) (- list-area.width (* 2 list-margin))
                           list-weights)
        down (grid.split-evenly (+ list-area.y list-margin)
                                (- list-area.height (* 2 list-margin)) rows)
        left (count-left count)]
    (fcollect [i 1 count]
      (let [(first row) (if (<= i left) (values 0 i) (values 4 (- i left)))]
        (fcollect [column 1 4] (get-area (. across (+ first column)) (. down row)))))))

(fn add-shirt-boxes [sheet {: game : team} ours?]
  "Next to each player the number that he wears, and at the right all numbers, bright if worn. If it
is the player's own team, both can be dragged."
  (let [club (. game.clubs team)
        [across] (grid.split-evenly shirts-area.x shirts-area.width 1)
        down (grid.split-evenly shirts-area.y shirts-area.height rows)
        extra {:draggable? true}]
    (each [i [area] (ipairs (list-rows club.squad-size))]
      (let [?shirt (rules.find-shirt club (. club.squad i))
            number (+ controls.shirt-box i -1)]
        (page.add-box sheet area colors.dark-blue)
        (page.write-centered sheet area [(if ?shirt (tostring ?shirt) "---")]
                             {:size :small :on colors.dark-blue
                              :color (if (not ?shirt) colors.black
                                         (<= ?shirt lineup-size) colors.white
                                         colors.light-blue)})
        (when ours? (page.add-control sheet number area colors.dark-blue extra))))
    (for [shirt 1 shirt-count]
      (let [area (get-area across (. down shirt))
            background (if (<= shirt lineup-size) colors.blue colors.dark-blue)]
        (page.add-box sheet area background)
        (page.write-centered sheet area [(tostring shirt)]
                             {:size :tiny :on background
                              :color (if (. club.shirts shirt) colors.sky-blue colors.pale-blue)})
        (when ours?
          (page.add-control sheet (+ controls.shirt shirt -1) area background extra))))))

(fn choose-name-color [game team place]
  "The color that shows what kind of player he is for this team."
  (let [player (. game.players place)]
    (if (and (teams.national? game team) player.club (teams.led-by-human? game player.club))
        colors.soft-yellow
        (< game.player-count place) colors.gold
        (not (availability.permitted? game team player)) colors.red
        (rules.borrowed? game team player) colors.light-violet
        (rules.lent-out? game team player) colors.sky-blue
        player.marked colors.white
        colors.silver)))

(fn shorten-name [{: first-name : second-name}]
  "The second name, and one letter of the first."
  (if (= first-name "") second-name
      (.. second-name " " (first-name:match "^[^\x80-\xBF][\x80-\xBF]*"))))

(fn describe-fact [player {: topic : dash? : describe} value]
  "What the list tells of a player in the last column."
  (if (= topic :positions) (positions.describe player)
      (and dash? (= value 0)) "-"
      (= topic :contracts) (let [{: day : month : year} player.contract-ends]
                             (string.format "%d.%d.%02d" day month (% year 100)))
      describe (describe value)
      (tostring value)))

(fn add-players [sheet {: game : team : topic : measures : notices-by-place}]
  "The name of each player, with what there is to know."
  (let [club (. game.clubs team)]
    (each [i [_ notice-area name-area fact-area] (ipairs (list-rows club.squad-size))]
      (let [place (. club.squad i)
            player (. game.players place)
            ?notice (. notices (. notices-by-place i))]
        (when ?notice
          (let [[text {: background : color}] ?notice]
            (page.add-button sheet notice-area [text] {:size :tiny : color : background})))
        (page.add-control sheet (+ controls.name i -1) name-area nil {:player place})
        (page.write-left sheet name-area
                         (.. " " (if player.marked "*" "") (shorten-name player))
                         {:size :large :color (choose-name-color game team place)})
        (page.write-left sheet fact-area
                         (describe-fact player (. topics topic) (. measures i))
                         {:size :small :color colors.light-blue})))))

(fn add-bar [sheet area buttons]
  "A row of buttons of the same width, as `[number texts]`; without a number they do nothing."
  (each [i place (ipairs (grid.split-evenly area.x area.width (length buttons)))]
    (let [[number texts ?extra] (. buttons i)
          button {:x place.start :y area.y :width place.size :height area.height}]
      (page.add-button sheet button texts {:size :tiny :color colors.silver
                                           :background colors.gray})
      (when number (page.add-control sheet number button colors.gray ?extra)))))

(fn add-topic [sheet topic width]
  "The button that changes what the list tells, forward and back."
  (let [area {:x top-bar.x :y top-bar.y : width :height top-bar.height}
        background (if (= topic 1) colors.gray colors.dark-gray)]
    (page.add-box sheet area background)
    (page.add-arrows sheet area background)
    (page.write-centered sheet area (page.split-rows (. topics topic :title))
                         {:size :tiny :on background
                          :color (if (= topic 1) colors.silver colors.soft-yellow)})
    (page.add-control sheet controls.topic area background)))

(fn add-top-bar [sheet {: game : team : topic : competition : competition-open?} under-21-team]
  "The buttons above the list."
  (let [club (. game.clubs team)
        buttons [[controls.general ["General" "Info"]]
                 [controls.related (if under-21-team ["Under 21" "Squad"]
                                       ["Transfer" "Ins/Outs"])]]]
    (when club.reserves
      (table.insert buttons [controls.reserves [club.english-short-name "B Squad"]]))
    (table.insert buttons [controls.tactics ["Match" "Tactics"]])
    (when competition
      (table.insert buttons [(when competition-open? controls.competition)
                             (page.split-rows (. game.competitions competition :name))]))
    (let [[first second] (grid.split-evenly top-bar.x top-bar.width (+ 1 (length buttons)))
          rest {:x second.start :y top-bar.y :height top-bar.height
                :width (- (+ top-bar.x top-bar.width) second.start)}]
      (add-topic sheet topic first.size)
      (add-bar sheet rest buttons))))

(fn add-bottom-bar [sheet {: next-match : team}]
  "The buttons below the list."
  (let [?opponent (when next-match
                    (if (= next-match.home team) next-match.away next-match.home))]
    (add-bar sheet bottom-bar
             [[(when next-match controls.opposition) ["Opposition" "Squad"] {:club ?opponent}]
              [(when next-match controls.meeting) ["Previous" "Meeting"]]
              [controls.last-match ["Previous" "Match"]]
              [controls.fixtures ["Fixtures" "& Results"]]
              [controls.tables ["View" "Tables"]]])
    (page.add-button sheet done-bar ["Done"] {:number controls.done :size :large
                                              :color colors.white :background colors.gray})))

(fn draw [measure {: game : team &as squad}]
  "The whole page. `squad` has the `:game`; the number of the `:team`; the `:topic`, by its place
among the `topics`, with the `:measures` for each player; the `:notices-by-place` about them; and if
there are any the `:competition` for a button, which only works if it is `:competition-open?`, and
the `:next-match`."
  (let [sheet (page.make-page measure)
        club (. game.clubs team)
        small {:size :tiny :color colors.white :background colors.gray}]
    (page.add-title sheet (.. club.english-long-name " Squad")
                    {:text (if (= 0 club.home-text-color) colors.soft-yellow
                               club.home-text-color)
                     :background club.home-color})
    (page.add-date sheet game.today)
    (page.add-button sheet print-area ["Print"] small)
    (page.add-control sheet controls.print print-area colors.gray)
    (when (and (teams.played? game team) (not club.manager) (not club.reserve-team))
      (page.add-button sheet apply-area ["Apply"] small)
      (page.add-control sheet controls.apply apply-area colors.gray))
    (add-top-bar sheet squad (teams.find-under-21 game team))
    (page.add-shade sheet list-area)
    (add-shirt-boxes sheet squad (teams.led-by-human? game team))
    (add-players sheet squad)
    (add-bottom-bar sheet squad)
    sheet))

(fn draw-shirts [measure squad]
  "Only what changes with the numbers of the shirts."
  (let [sheet (page.make-page measure)]
    (add-shirt-boxes sheet squad true)
    sheet))

{: controls : topics : draw : draw-shirts}
