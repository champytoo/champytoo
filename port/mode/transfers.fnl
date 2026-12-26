;; transfers.fnl -- The menu of transfers, and the lists that it and a team's page lead to.

(local bar (require :ui.bar))
(local menu (require :ui.menu))
(local transfers-page (require :ui.transfers))
(local transfers (require :sim.transfers))

(local months-width 141)
(local direction-width 101)

;; The lists by month, as the menu has them.
(local lists [{:kind :british :text "British Transfers"} {:kind :italian :text "Italian Transfers"}
              {:kind :german :text "German Transfers"} {:kind :french :text "French Transfers"}
              {:kind :spanish :text "Spanish Transfers"} {:kind :dutch :text "Dutch Transfers"}
              {:kind :belgian :text "Belgian Transfers"}
              {:kind :portuguese :text "Portuguese Transfers"}
              {:kind :other :text "Other Transfers" :always? true}
              {:kind :released :text "Players Released" :always? true}])

(fn ask-with-effect [display useless?]
  "Wait for a click on a control that is not useless now."
  (var control (display.ask))
  (while (useless? control) (set control (display.ask)))
  control)

(fn browse [game view display]
  "Turn the pages of a list until the player leaves it, or clicks one of the buttons above it, whose
place among them is returned."
  (let [(previous next) (transfers-page.get-turning-controls view)
        last-page (math.max 1 (transfers-page.count-pages view.transfers))]
    (var page-number 1)
    (var control nil)
    (while (not (and control (or (= control bar.done-control) (< control previous))))
      (display.show (transfers-page.draw display.measure game view page-number))
      (set control (ask-with-effect display (fn [clicked]
                                              (or (and (= clicked previous) (= page-number 1))
                                                  (and (= clicked next)
                                                       (= page-number last-page))))))
      (set page-number (+ page-number (if (= control previous) -1 (= control next) 1 0))))
    (when (< control previous) (+ control 1))))

(fn name-both-clubs [{: clubs}]
  "A function that tells where a player went from and to."
  (fn [{: from : to}]
    (.. (. clubs from :english-short-name) " to " (. clubs to :english-short-name))))

(fn show-latest [{: read-game : read-transfers} display]
  "Show the transfers since the player last went on."
  (let [game (read-game)]
    (browse game {:title "Transfers" :subtitle "Most Recent" :buttons []
                  :transfers (transfers.list-latest game (read-transfers))
                  :describe-clubs (name-both-clubs game)}
            display)))

(fn show-months [kind {: read-game : read-transfers : keep-bug?} display]
  "Show the transfers of one kind, month by month, beginning with this one."
  (let [game (read-game)
        all (read-transfers)
        title (accumulate [title nil _ list (ipairs lists)]
                (if (= list.kind kind) list.text title))]
    (var shown game.today)
    (while shown
      (let [?button (browse game {: title :subtitle (transfers-page.describe-month shown)
                                  :buttons ["<< Month" "Month >>"] :bar-width months-width
                                  :transfers (transfers.list-month game all kind shown.month)
                                  :describe-clubs (name-both-clubs game)}
                            display)]
        (set shown (when ?button
                     (transfers.turn-month game.today shown (if (= ?button 1) -1 1)
                                           keep-bug?)))))))

(fn show-team [team {: read-game : read-transfers} display]
  "Show who came to a team, and at a click who left it."
  (let [game (read-game)
        all (read-transfers)
        club (. game.clubs team)
        describe (fn [direction] (if (= direction :in) "Players In" "Players Out"))]
    (var ?direction :in)
    (while ?direction
      (let [direction ?direction
            other (if (= direction :in) :out :in)
            (side word) (if (= direction :in) (values :from "From ") (values :to "To "))]
        (set ?direction
             (when (browse game
                           {:title club.english-long-name
                            :colors {:text club.home-text-color :background club.home-color}
                            :subtitle (.. (describe direction) " "
                                          (transfers-page.describe-season game.season))
                            :buttons [(describe other)] :bar-width direction-width
                            :transfers (transfers.list-team all team direction)
                            :describe-clubs
                            (fn [transfer]
                              (.. word (. game.clubs (. transfer side) :english-short-name)))}
                           display)
               other))))))

(fn list-items [game {: open}]
  "The buttons of the menu: their control, their text, and what they open."
  (let [items [{:text "Player Search" :open open.search}
               {:text "View Shortlist" :open open.shortlist}
               {:text "Latest Transfers" :open open.latest}]]
    (each [_ {: kind : text : always?} (ipairs lists)]
      (table.insert items (if (or always? (transfers.played? game kind))
                              {: text :open (fn [] (open.months kind))} false)))
    (icollect [i item (ipairs items)]
      (when item (set item.number (- i 1)) item))))

(fn show-menu [{: read-game &as actions} display]
  "Show the menu until the player leaves it. `actions` has `read-game` and `read-transfers`, for how
things are now; `keep-bug?`, whether to give months the original's year; and `open`, a function for
each page that can follow."
  (var ?chosen {})
  (while ?chosen
    (let [game (read-game)
          items (list-items game actions)]
      (display.show (menu.draw display.measure {:title "Player Search & Transfers"
                                                :today game.today : items}))
      (let [control (display.ask)]
        (set ?chosen (accumulate [?found nil _ item (ipairs items)]
                       (if (= control item.number) item ?found)))
        (when ?chosen (?chosen.open))))))

{: show-menu : show-latest : show-months : show-team}
