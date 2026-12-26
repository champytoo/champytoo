;; search.fnl -- The search for players, and the shortlist of a team, which is one too.

(local bar (require :ui.bar))
(local names (require :ui.names))
(local rules (require :sim.search))
(local search-page (require :ui.search))
(local skills-mode (require :mode.skills))

(local controls search-page.controls)
(local longest-words 30)
(local scout-names {:league-scout-1 "first league scout" :league-scout-2 "second league scout"
                    :league-scout-3 "third league scout" :european-scout "European scout"
                    :world-scout "World scout"})

(fn fits-words? [game player words]
  "Does the name of a player, of his club or of his country begin with what was typed?"
  (let [club (. game.clubs player.club)
        nation (or (. game.clubs player.nation) {})
        texts (names.list-forms player)]
    (each [_ {: english-long-name : english-short-name} (ipairs [club nation])]
      (table.insert texts english-long-name)
      (table.insert texts english-short-name))
    (accumulate [found? false _ text (ipairs texts) &until found?]
      (names.starts-with? text words))))

(fn begin [team shortlist? {: read-game : recall : keep-bug?}]
  "The state of the page when it opens. The search goes on with what it was for the last time."
  (let [usual (rules.get-usual-place (read-game) team shortlist?)]
    {: team : shortlist? :words "" :removing? false
     :criteria (or (when (not shortlist?) (recall)) (rules.reset usual))
     :named? fits-words? : keep-bug?}))

(fn find [search {: read-game : answers}]
  "Look for the players anew."
  (set search.game (read-game))
  (set search.found (rules.find search.game search answers))
  (set search.page-count (math.ceil (/ (length search.found) search-page.rows)))
  (set search.page-number 1))

(fn describe-players [{: team : criteria : found : page-number} answers]
  "Those on the current page of the list, with what the page tells of each."
  (let [before (* search-page.rows (- page-number 1))
        ?scout (. rules.scouts criteria.place)]
    (fcollect [i (+ before 1) (math.min (length found) (+ before search-page.rows))]
      (let [number (. found i)]
        {: number
         :marked? (and ?scout (= :highly (answers.recommend team ?scout number)))
         :standing (answers.get-standing team number)
         :value (answers.estimate-value team number)}))))

(fn show [{: team : criteria : removing? &as search} {: read-game : answers} display]
  "Show the page as things are now."
  (set search.game (read-game))
  (set search.funds (answers.get-funds team))
  (set search.players (describe-players search answers))
  (set search.shown-place criteria.place)      ; the scout whom its button replaces
  (display.show (search-page.draw display.measure search))
  (when removing? (display.open-players false)))

(fn reset [{: criteria &as search} display]
  "Forget the choices, and draw the buttons that this changes."
  (let [new (rules.reset criteria.usual-place)
        changed (icollect [place {: name} (ipairs rules.questions)]
                  (when (not= (. new name) (. criteria name)) place))]
    (set search.criteria new)
    (display.change (search-page.draw-choices display.measure search changed))))

(fn type-words [{: criteria &as search} {: type-words}]
  "Look for a name among all players."
  (set search.words (type-words "Text Search" "Please enter text to search for" longest-words))
  (set search.criteria (rules.reset criteria.usual-place))
  (set search.criteria.place :anywhere)
  (set search.criteria.words :typed))

(fn choose [{: criteria &as search} control actions display]
  "Change one of the choices. Returns whether that needs a new search."
  (let [place (+ 1 (- control controls.choice))
        {: name} (. rules.questions place)]
    (rules.turn criteria name (if (display.on-left-half?) -1 1))
    (if (and (= name :words) (= criteria.words :typed))
        (do (type-words search actions) true)
        (do (display.change (search-page.draw-choices display.measure search [place])) false))))

(fn replace-scout [{: team : shown-place} {: confirm : tell : hire-scout}]
  "Hire another scout, if the player is sure. Returns whether he did."
  (let [scout (. scout-names shown-place)
        sure? (confirm team "Re-Appoint Scout" (.. "Appoint a new " scout " ?"))]
    (when sure?
      (tell team "Scout Appointed" (.. "A new " scout " has now been appointed."))
      (hire-scout team (. rules.scouts shown-place)))
    sure?))

(fn remove [{: game : team : found : page-number &as search} control {: confirm : tell : forget}]
  "Take a player off the shortlist, if that is what the click was for. Returns whether he went."
  (if (not search.removing?) false
      (let [row (+ 1 (- control controls.player))
            number (. found (+ row (* search-page.rows (- page-number 1))))
            player (. game.players number)
            name (names.describe player)
            sure? (confirm team "Remove From Shortlist"
                       (.. "Remove " name " from your shortlist ?"))]
        (when sure?
          (tell team (.. player.second-name " Removed From Shortlist")
                (.. name " has now been removed from your shortlist."))
          (forget team number))
        (set search.removing? false)
        sure?)))

(fn turn-page [{: page-number : page-count &as search} step]
  "Go to the page before or after, if there is one."
  (let [new (+ page-number step)
        there? (<= 1 new page-count)]
    (when there? (set search.page-number new))
    there?))

(fn among? [control first count]
  "Is it one of so many controls from the first?"
  (and (<= first control) (< control (+ first count))))

(fn follow [search control actions display]
  "Do what a click asks for. Returns `:find` if the search has to be made again, `:show` if only
the page has to be, or nil."
  (if (= control controls.reset) (reset search display)
      (= control controls.search) :find
      (= control controls.skills)
      (do (skills-mode.run actions.read-game search.team search.criteria display) :show)
      (= control controls.remove)
      (do (set search.removing? (not search.removing?))
          (display.change (search-page.draw-removing display.measure search))
          (display.open-players (not search.removing?)))
      (= control controls.appoint) (if (replace-scout search actions) :find :show)
      (among? control controls.player search-page.rows)
      (if (remove search control actions) :find :show)
      (among? control controls.club search-page.rows) (if search.shortlist? :find :show)
      (= control controls.previous) (when (turn-page search -1) :show)
      (= control controls.next) (when (turn-page search 1) :show)
      (among? control controls.choice (length rules.questions))
      (when (choose search control actions display) :find)))

(fn run [team shortlist? {: remember &as actions} display]
  "Show the page until the player leaves it.

`actions` has `read-game`, for the game as it is now; `answers`, what the simulation knows; `recall`
and `remember`, for the criteria of the last search; `confirm` and `tell`, for messages, and
`type-words`; `hire-scout` and `forget`, which change a team's scouts and its shortlist; and
`keep-bug?`, whether to look for the original's ages."
  (let [search (begin team shortlist? actions)]
    (var ?next :find)
    (var done? false)
    (while (not done?)
      (when (= ?next :find) (find search actions))
      (when ?next (show search actions display))
      (let [control (display.ask)]
        (set done? (= control bar.done-control))
        (set ?next (when (not done?) (follow search control actions display)))))
    (when (not shortlist?)
      (remember (if (= search.criteria.words :typed) (rules.reset search.criteria.usual-place)
                    search.criteria)))))

{: run}
