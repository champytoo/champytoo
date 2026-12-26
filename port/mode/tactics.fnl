;; tactics.fnl -- Show the page of a team's tactics until the player leaves it.

(local formations (require :sim.formations))
(local lineups (require :sim.lineup))
(local names (require :ui.names))
(local substitution (require :sim.substitution))
(local tactics-page (require :ui.tactics))
(local teams (require :sim.teams))

(local controls tactics-page.controls)
(local shirt-count 16)
(local place-count 31)
(local number-words ["one" "two" "three" "four" "five" "six" "seven" "eight" "nine" "ten"
                     "eleven" "twelve"])

(fn list-range [first count]
  "The numbers of the first and the last of some controls that follow each other."
  [first (+ first count -1)])

(fn belongs? [control first count]
  "Is it one of the controls that follow each other from `first` on?"
  (and control (<= first control) (< control (+ first count))))

(fn prepare [{: team : side : shootout? : chosen-formation} {: read-game : read-match : answers}]
  "Everything that the page shows."
  (let [game (read-game)
        live-match (read-match)
        club (. game.clubs team)
        lineup (lineups.make-lineup club (. game.competitions live-match.competition)
                                    (if (= side :away) live-match.away-entries
                                        live-match.home-entries))]
    {: game : team : side : shootout? : live-match : lineup
     :ours? (teams.led-by-human? game team)
     :formation (or chosen-formation (lineups.find-formation lineup))
     :style club.current-style
     :next-match (answers.find-next-match team)}))

(fn find-shirt [control first]
  "The shirt whose mark or name something was dropped on, or nil."
  (if (belongs? control first shirt-count) (- control first -1)
      (belongs? control controls.name shirt-count) (- control controls.name -1)))

(fn move-mark [{: lineup : shootout?} role picked display]
  "Let another player do what the mark that is dragged stands for."
  (let [first (. controls role)
        range (list-range first shirt-count)
        shirt (- picked first -1)
        ?other (find-shirt (display.ask-target {:wake range}) first)
        {: club} lineup]
    (when (and ?other (not= ?other shirt) (lineups.plays? lineup ?other))
      (if (= role :penalties) (lineups.change-penalty-taker club shirt ?other shootout?)
          (set (. club role) ?other))
      (when (= role :captain) (set club.captain-chosen true)))))

(fn move-player [{: lineup} page picked display]
  "Put a player at another place, or with the right button tell him where to run."
  (let [shirt (- picked controls.on-pitch -1)
        right? (display.right-button?)
        target (display.ask-target {:stop (list-range controls.on-pitch shirt-count)
                                    :wake (list-range controls.place place-count)})
        ?place (when (belongs? target controls.place place-count) (- target controls.place))]
    (when ?place
      (if (not right?)
          (when (not= ?place (. lineup.club.places shirt))
            (lineups.move-player lineup shirt ?place)
            (set page.chosen-formation nil))
          (< 0 ?place) (set (. lineup.club.runs shirt) ?place)))))

(fn describe-player [{: game : lineup} shirt]
  "The number and name of a player, as a message names him."
  (.. shirt " " (names.describe-wearer lineup game.players shirt)))

(fn bring-on [{: lineup : game : live-match : side : team &as tactics} page picked actions display]
  "Bring on the player whose shirt is dragged onto that of another, or the other way round. True if
the page has to be shown again."
  (let [target (display.ask-target {})
        shirt (- picked controls.shirt -1)
        ?other (when (belongs? target controls.shirt shirt-count) (- target controls.shirt -1))
        (?coming ?gone) (when (and ?other (not= ?other shirt))
                     (substitution.sort-out lineup shirt ?other))
        competition (. game.competitions live-match.competition)]
    (when ?coming
      (if (substitution.any-left? live-match side competition)
          (do (substitution.substitute lineup live-match side ?coming ?gone)
              (table.insert page.coming-on (describe-player tactics ?coming))
              (table.insert page.going-off (describe-player tactics ?gone)))
          (actions.open.message team "Maximum Subs"
                                (string.format
                                  "A maximum of %s substitutions may be made in %s matches."
                                  (. number-words competition.most-substitutions)
                                  competition.name))))
    (not= nil ?coming)))

(fn turn [value count display]
  "The next of so many choices, or the one before it if the left half was clicked."
  (+ 1 (% (+ value (if (display.on-left-half?) -2 0)) count)))

(fn undo [page]
  "Bring back what the page began with."
  (page.restore)
  (set page.coming-on [])
  (set page.going-off [])
  (set page.chosen-formation nil))

(fn confirm [{: team : coming-on : going-off &as page} {: open}]
  "Ask whether the players shall really be exchanged, and if not bring everything back."
  (when (and (< 0 (length coming-on))
             (not (open.question team "Confirm Substitution"
                                 (string.format (.. "You have chosen to bring on %s to replace %s. "
                                                    "Complete the substitution ?")
                                                (names.join coming-on) (names.join going-off)))))
    (undo page)))

(fn drag [tactics page control actions display]
  "Do what dragging this control means. True if the page has to be shown again."
  (let [role (accumulate [?found nil _ role (ipairs [:captain :penalties :corners :free-kicks])]
               (if (belongs? control (. controls role) shirt-count) role ?found))]
    (if role (do (move-mark tactics role control display) true)
        (belongs? control controls.on-pitch shirt-count)
        (do (move-player tactics page control display) true)
        (belongs? control controls.shirt shirt-count)
        (bring-on tactics page control actions display))))

(fn store [{: team : lineup : live-match} actions]
  "Keep what was changed."
  (actions.store-club team lineup.club)
  (when lineup.entries (actions.store-match live-match)))

(fn use-choice [{: lineup : game : formation : style : next-match} page control actions display]
  "Do what a click on one of the buttons means. True if that changes something."
  (let [{: club} lineup]
    (if (= control controls.formation)
        (let [number (turn (or formation 0) (length formations) display)]
          (lineups.use-formation lineup number game.players)
          (set page.chosen-formation number)
          true)
        (= control controls.style)
        (do (set club.current-style (turn style (length tactics-page.styles) display)) true)
        (= control controls.undo) (do (undo page) false)
        (= control controls.rules)
        (do (actions.open.rules next-match.competition next-match.round) false))))

(fn wait-for-change [tactics page actions display]
  "Wait until something was clicked or dragged so that the page has to be shown again. Returns the
number of the control."
  (var (control done?) (values nil false))
  (while (not done?)
    (set control (display.ask))
    (let [drag? (display.draggable? control)
          act (if drag? drag use-choice)
          changed? (act tactics page control actions display)]
      (when changed? (store tactics actions))
      (set done? (or changed? (not drag?)))))
  control)

(fn run [{: team : side : shootout?} actions display]
  "Show the page of the team with this number, which is the `:home` or `:away` `:side` if there is a
match; before a `:shootout?` five are named for it.

`display` is that of all pages. `actions` has `read-game` and `read-match`, for how things are now;
`store-club` and `store-match` for those that were changed; `keep`, which returns a function to
bring a team and the match back; `answers`, the rules that are asked; and `open`, a function for
each page that can follow."
  (let [page {: team : side : shootout? :restore (actions.keep team) :coming-on [] :going-off []}
        game (actions.read-game)]
    (when (teams.led-by-human? game team)
      (lineups.name-takers (. game.clubs team) shootout?)
      (actions.store-club team (. game.clubs team)))
    (var control nil)
    (while (not= control controls.done)
      (let [tactics (prepare page actions)]
        (display.show (tactics-page.draw display.measure tactics))
        (set control (wait-for-change tactics page actions display))))
    (confirm page actions)))

{: run}
