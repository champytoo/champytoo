;; skills.fnl -- The page to choose how much of each skill a search is for.

(local bar (require :ui.bar))
(local rules (require :sim.skills))
(local search (require :sim.search))
(local skills-page (require :ui.skills))

(fn change-limit [skills control]
  "Follow a button for one of the limits. Returns the place of the skill and its `:least` or
`:most`, or nothing if the limit cannot go further."
  (let [(place side step) (skills-page.find-change control)
        limits (. skills (. rules.skills place :name))
        new (+ (. limits side) step)]
    (when (<= rules.least new rules.most)
      (set (. limits side) new)
      (values place side))))

(fn run [read-game team criteria display]
  "Show the page until the player leaves it. It changes the `:skills` of the criteria."
  (var control skills-page.reset-control)
  (while (not= control bar.done-control)
    (display.show (skills-page.draw display.measure (read-game) team criteria.skills))
    (set control (display.ask))
    (while (not (or (= control bar.done-control) (= control skills-page.reset-control)))
      (let [(?place side) (change-limit criteria.skills control)]
        (when ?place
          (display.change (skills-page.draw-number display.measure ?place criteria.skills side)))
        (set control (display.ask))))
    (when (= control skills-page.reset-control)
      (set criteria.skills (search.reset-skills)))))

{: run}
