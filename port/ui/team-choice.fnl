;; team-choice.fnl -- The page where a team is chosen from a list, sorted into several kinds.

(local colors (require :ui.colors))
(local grid (require :ui.grid))
(local page (require :ui.page))
(local teams (require :sim.teams))

(local rows 15)
(local columns 3)
(local teams-per-page (* rows columns))
(local list-area {:x 20 :y 99 :width 601 :height 337})
(local list-margin 2)
(local name-share 4)             ; of a column, for one that the country has
(local first-kind-control 80)
(local first-page-control 49)    ; what the button of page 1 follows
(local done-control 99)
(local kinds-bar {:x 10 :y 65 :width 621 :height 31})
(local bottom-bar {:x 10 :y 445 :width 621 :height 31})
(local done-share 3)             ; of the bar, for one that each page has
(local country-size 3)           ; letters
(local least-reputation 5)       ; of the other European clubs
(local top-reputation 10)
(local character "[%z\1-\127\194-\244][\128-\191]*")

;; The kinds that have a button, and what it says.
(local kinds [{:kind :represented :texts ["Represented" "Teams"]}
              {:kind :national :texts ["International" "Teams"]}
              {:kind :under-21 :texts ["Under 21" "Teams"]}
              {:kind :top-european :texts ["Top European" "Teams"]}
              {:kind :other-european :texts ["Other European" "Teams"]}
              {:kind :rest-of-world :texts ["Rest Of" "The World"]}
              {:kind :non-league :texts ["Non League" "Teams"]}])

(fn foreign-club? [game number]
  "Is it a club that plays in no league here?"
  (not (or (teams.national? game number) (teams.played? game number))))

(fn european-club? [game number least most]
  "Is it a foreign club from Europe with a reputation in this range?"
  (let [{: reputation} (. game.clubs number)]
    (and (foreign-club? game number)
         (= :europe (teams.get-continent game number))
         (<= least reputation most))))

(fn plays-here? [game number]
  "Is its country one whose leagues are played?"
  (let [{: nation} (. game.clubs number)]
    (and (= :number (type nation)) (teams.played? game nation))))

(fn of-kind? [game number kind]
  "Does the team belong in the list of this kind? `:vacant` is for a manager who looks for a job,
and `:human` are the teams that people manage."
  (let [{: under-21-team : reserve-team : squad-size} (. game.clubs number)]
    (case kind
      :vacant (and (teams.played? game number) (not reserve-team))
      :represented (teams.played? game number)
      :national (and (teams.national? game number) (not under-21-team))
      :under-21 under-21-team
      :top-european (european-club? game number top-reputation math.huge)
      :other-european (and (not (plays-here? game number)) (< 0 squad-size)
                           (european-club? game number least-reputation (- top-reputation 1)))
      :rest-of-world (and (foreign-club? game number)
                          (not= :europe (teams.get-continent game number)))
      :non-league (and (not (teams.played? game number)) (plays-here? game number)
                       (not under-21-team))
      :human (not= nil (teams.get-human game number)))))

(fn fits? [game number {: kind :only ?only :except ?except}]
  "Does a request ask for this team?"
  (and (teams.real? game number)
       (of-kind? game number kind)
       (or (= kind :vacant) (not= number ?except))
       (or (= nil ?only) (= (teams.national? game number) (= ?only :national)))))

(fn list-teams [game request]
  "The teams to choose from by name, first those that people lead."
  (let [(first others) (values [] [])]
    (each [_ number (ipairs game.club-order)]
      (when (fits? game number request)
        (table.insert (if (teams.led-by-human? game number) first others) number)))
    (each [_ number (ipairs others)] (table.insert first number))
    first))

(fn get-name [game ?number]
  "What the list calls a team, or nothing if there is none."
  (or (?. game.clubs ?number :english-short-name) ""))

(fn shorten [name other]
  "As many letters of a name as tell it from another."
  (let [(letters others) (values (icollect [letter (name:gmatch character)] letter)
                                 (icollect [letter (other:gmatch character)] letter))]
    (var count 1)
    (while (and (. letters (+ count 1)) (= (. letters count) (. others count)))
      (set count (+ count 1)))
    (table.concat letters "" 1 (math.min count (length letters)))))

(fn describe-page [game numbers which kind]
  "Which names are on a page of the list, such as `A - Lin`."
  (let [last-place (* which teams-per-page)
        before (- last-place teams-per-page)]
    (var first-place (+ before 1))
    (when (and (= which 1) (or (= kind :vacant) (= kind :represented) (= kind :national)))
      (while (and (. numbers first-place) (teams.led-by-human? game (. numbers first-place)))
        (set first-place (+ first-place 1))))          ; these are not in their place by name
    (let [last-number (. numbers (math.min last-place (length numbers)))
          text (.. (shorten (get-name game (. numbers first-place))
                            (get-name game (. numbers before)))
                   " - "
                   (shorten (get-name game last-number)
                            (get-name game (. numbers (+ last-place 1)))))]
      (pick-values 1 (text:gsub "U21.*$" "")))))

(fn describe-origin [game number kind]
  "Where a team is from, for behind its name."
  (let [{: nation : division} (. game.clubs number)]
    (if (teams.national? game number) "(Int)"
        (= kind :vacant) (.. "(" (. game.competitions (+ division 1) :code) ")")
        (.. "(" (string.sub (get-name game nation) 1 country-size) ")"))))

(fn offered? [kind {:only ?only :except ?except}]
  "Does the button of a kind work? With a team left out, the choice is for that team."
  (let [national? (or (= kind :national) (= kind :under-21))]
    (or (= nil ?except)
        (if (= ?only :club) (not national?) national?))))

(fn add-kinds [sheet request]
  "The buttons for the kinds of teams."
  (each [i place (ipairs (grid.split-evenly kinds-bar.x kinds-bar.width (length kinds)))]
    (let [{: kind : texts} (. kinds i)
          offered? (offered? kind request)
          chosen? (= kind request.kind)]
      (page.add-button sheet {:x place.start :y kinds-bar.y
                              :width place.size :height kinds-bar.height}
                       texts
                       {:number (when offered? (+ first-kind-control i -1))
                        :size :tiny
                        :color (if (not offered?) colors.light-gray
                                   chosen? colors.soft-yellow
                                   colors.white)
                        :background (if chosen? colors.dark-gray colors.gray)}))))

(fn add-bottom [sheet game numbers page-number page-count kind]
  "The button to leave, and one for each page of the list if there are several."
  (let [weights [done-share]]
    (when (< 1 page-count) (for [_ 1 page-count] (table.insert weights 1)))
    (each [i place (ipairs (grid.split bottom-bar.x bottom-bar.width weights))]
      (let [which (- i 1)
            area {:x place.start :y bottom-bar.y :width place.size :height bottom-bar.height}]
        (if (= which 0)
            (page.add-button sheet area ["Done"] {:number done-control :size :large
                                                  :color colors.white :background colors.gray})
            (page.add-button sheet area [(describe-page game numbers which kind)]
                             (let [open? (= which page-number)]
                               {:number (+ first-page-control which)
                                :size :small
                                :color (if open? colors.soft-yellow colors.white)
                                :background (if open? colors.dark-gray colors.gray)})))))))

(fn add-list [sheet game numbers page-number kind]
  "The names on this page of the list, each with where the team is from."
  (page.add-shade sheet list-area)
  (let [{: x : y : width : height} list-area
        inner-x (+ x list-margin)
        weights (fcollect [i 1 (* 2 columns)] (if (= 1 (% i 2)) name-share 1))
        across (grid.split inner-x (- width (* 2 list-margin)) weights)
        down (grid.split-evenly (+ y list-margin) (- height (* 2 list-margin)) (+ rows 1))
        half-row (math.floor (/ (. down 1 :size) 2))
        before (* (- page-number 1) teams-per-page)]
    (for [i 0 (- teams-per-page 1)]
      (let [?number (. numbers (+ before i 1))
            column (* 2 (math.floor (/ i rows)))
            row (. down (+ 1 (% i rows)))
            get-area (fn [place] {:x place.start :y (+ row.start half-row)
                                  :width place.size :height row.size})]
        (when ?number
          (let [name-area (get-area (. across (+ column 1)))]
            (page.add-control sheet i name-area)
            (page.write-left sheet name-area (get-name game ?number)
                             {:size :large
                              :color (if (teams.led-by-human? game ?number) colors.soft-yellow
                                         colors.silver)})
            (page.write-left sheet (get-area (. across (+ column 2)))
                             (describe-origin game ?number kind)
                             {:size :small :color colors.orange})))))))

(fn draw [game request numbers page-number measure]
  "The whole page."
  (let [{: kind :only ?only :player ?player} request
        page-count (math.ceil (/ (length numbers) teams-per-page))
        sheet (page.make-page measure)]
    (page.add-title sheet (.. (if ?player (.. "Player #" ?player " ") "") "Select Team"))
    (when (and (not= kind :vacant) game.today) (page.add-date sheet game.today))
    (when (< 1 page-count) (page.add-page-count sheet page-number page-count))
    (when (and (not= kind :vacant) (not= kind :human) (not= ?only :national))
      (add-kinds sheet request))
    (add-bottom sheet game numbers page-number page-count kind)
    (add-list sheet game numbers page-number kind)
    sheet))

(fn choose-from [game request numbers display]
  "Show the list until a team is chosen, whose number is returned, or another kind, or neither."
  (var page-number 1)
  (var (?team ?kind) nil)
  (var done? false)
  (while (not done?)
    (display.show (draw game request numbers page-number display.measure))
    (let [control (display.ask (+ first-page-control page-number))]
      (if (= control done-control) (set done? true)
          (<= first-kind-control control)
          (set (?kind done?) (values (. kinds (- control first-kind-control -1) :kind) true))
          (< first-page-control control) (set page-number (- control first-page-control))
          (set (?team done?)
               (values (. numbers (+ (* (- page-number 1) teams-per-page) control 1)) true)))))
  (values ?team ?kind))

(fn choose [game request display]
  "Let the player choose a team; returns its number, or nil for none, and the kind shown last.

`request` has the `:kind` to begin with, and if wanted `:only`, `:club` or `:national`; `:except`, a
team to leave out; and `:player`, the number of a new manager. `display` can `measure` a text,
`show` a page, and `ask` for the number of a control, other than one that does nothing."
  (var kind (if (and (= request.kind :represented) (= request.only :national)) :national
                request.kind))
  (var (?team done?) (values nil false))
  (while (not done?)
    (let [current {: kind :only request.only :except request.except :player request.player}
          numbers (list-teams game current)
          ?fixed (accumulate [?found nil _ number (ipairs numbers)]
                   (if (= number game.offered-club) number ?found))]
      (if ?fixed (set (?team done?) (values ?fixed true))
          (= 1 (length numbers)) (set (?team done?) (values (. numbers 1) true))
          (let [(?chosen ?kind) (choose-from game current numbers display)]
            (if ?kind (set kind ?kind)
                (set (?team done?) (values ?chosen true)))))))
  (values ?team kind))

{: choose}
