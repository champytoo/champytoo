;; squad.fnl -- Show the page of a team until the player leaves it.

(local availability (require :sim.availability))
(local calendar (require :sim.calendar))
(local rules (require :sim.squad))
(local squad-page (require :ui.squad))
(local teams (require :sim.teams))

(local controls squad-page.controls)
(local topics squad-page.topics)
(local shirt-controls {:stop [controls.shirt controls.done]})     ; nothing is dropped there
(local first-day {:day 15 :month 7})       ; no match of the season is before it

(fn measure-players [game team topic answers]
  "What the list tells of each player, as a number."
  (let [national? (teams.national? game team)]
    (icollect [_ place (ipairs (rules.list-players (. game.clubs team)))]
      (answers.with-own-season game team place
        (fn []
          (if (= topic :value) (answers.estimate-value place)
              (rules.measure game (. game.players place) topic national?)))))))

(fn prepare [team topic {: read-game : store : answers}]
  "Everything that the page shows, with the players in their order."
  (let [game (read-game)
        club (. game.clubs team)
        ?next-match (answers.find-next-match team)
        [?competition] (answers.list-competitions team false)
        measures (measure-players game team (. topics topic :topic) answers)]
    (rules.sort club measures)
    (store.squad team club)
    (let [best (if (teams.led-by-human? game team) {} (rules.find-best game club))]
      (store.marks best)
      (each [_ place (ipairs (rules.list-players club))]
        (when (<= place game.player-count)
          (set (. game.players place :marked) (= true (. best place))))))
    (let [notices-by-place {}]
      (each [i place (ipairs (rules.list-players club))]
        (set (. notices-by-place i) (availability.check game team place ?next-match answers)))
      {: game : team : topic : measures : notices-by-place :next-match ?next-match
       :competition ?competition :competition-open? (answers.competition-open?)})))

(fn find-player-at [club control]
  "The player whose number or name has this control, or nil."
  (let [place (- control (if (<= controls.name control) controls.name controls.shirt-box) -1)]
    (when (<= place club.squad-size) (. club.squad place))))

(fn move-shirt [squad picked ?target store]
  "Do what dragging one control onto another means; true if that changed anything."
  (let [{: game : team} squad
        club (. game.clubs team)
        from-list? (< picked controls.shirt)
        ?shirt (if from-list? (rules.find-shirt club (find-player-at club picked))
                   (- picked controls.shirt -1))
        ?player (when ?target (find-player-at club ?target))
        change? (and ?shirt (or ?player (and from-list? (not ?target))))]
    (when change?
      (if ?player (rules.give-shirt club ?shirt ?player)
          (set (. club.shirts ?shirt) nil))
      (store.squad team club))
    change?))

(fn wait-for-click [squad {: store : open} display]
  "Let the player drag shirts and print, until a control is clicked that leads on; returns that."
  (var ?chosen nil)
  (while (not ?chosen)
    (let [control (display.ask)]
      (if (display.draggable? control)
          (when (move-shirt squad control (display.ask-target shirt-controls) store)
            (display.change (squad-page.draw-shirts display.measure squad)))
          (= control controls.print) (open.print squad.team)
          (set ?chosen control))))
  ?chosen)

(fn find-report [team {: answers} today ?opponent]
  "The report of the last match of a team this season, if wanted against one opponent, or nil."
  (var date today)
  (var (?report over?) (values nil false))
  (while (not (or ?report over?))
    (let [(?match ?found) (answers.find-earlier-match team date)]
      (set date (or ?found date))
      (if (and ?match ?match.report (or (= nil ?opponent) (= ?match.home ?opponent)
                                        (= ?match.away ?opponent)))
          (set ?report ?match.report)
          (do (set date (calendar.get-day-before date))
              (set over? (and (= date.day first-day.day) (= date.month first-day.month)))))))
  ?report)

(fn show-report [{: game : team} actions ?opponent missing]
  "The report of an earlier match, or a message that there is none."
  (let [?report (find-report team actions game.today ?opponent)]
    (if ?report (actions.open.report ?report)
        (actions.open.message team missing))))

(fn show-tables [{: team} {: answers : open}]
  "The table of each competition that the team is in."
  (let [competitions (answers.list-competitions team true)]
    (each [_ competition (ipairs competitions)] (open.table competition team))
    (when (= 0 (length competitions)) (open.message team "No tables found"))))

(fn follow [{: game : team : next-match : competition &as squad} control {: open &as actions}]
  "Show the page that a button leads to."
  (let [club (. game.clubs team)
        ?under-21 (teams.find-under-21 game team)]
    (if (= control controls.general) (open.general team)
        (= control controls.related) (if ?under-21 (open.squad ?under-21) (open.transfers team))
        (= control controls.reserves) (open.squad club.reserves)
        (= control controls.tactics) (open.tactics team)
        (= control controls.competition) (open.competition competition)
        (= control controls.meeting)
        (show-report squad actions (if (= next-match.home team) next-match.away next-match.home)
                     "No stats available for previous meeting")
        (= control controls.last-match)
        (show-report squad actions nil "No stats available for previous match")
        (= control controls.fixtures) (open.fixtures team)
        (= control controls.tables) (show-tables squad actions)
        (= control controls.apply) (open.application team))))

(fn run [team actions display]
  "Show the page of the team with this number.

`display` is that of all pages. `actions` has `read-game`, for the game as it is now; `store`, what
to do with a changed `squad` and with the `marks` on players; `answers`, the rules that are asked;
and `open`, a function for each page that can follow."
  (var topic 1)
  (var done? false)
  (while (not done?)
    (actions.choose-photo team)
    (let [squad (prepare team topic actions)]
      (display.show (squad-page.draw display.measure squad))
      (let [control (wait-for-click squad actions display)]
        (if (= control controls.done) (set done? true)
            (= control controls.topic)
            (set topic (+ 1 (% (+ topic (if (display.on-left-half?) -2 0)) (length topics))))
            (follow squad control actions))))))

{: run}
