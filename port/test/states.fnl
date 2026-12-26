;; states.fnl -- Snapshots that tests start from, made when they are first needed.

(local driver (require :test.driver))
(local setup (require :test.setup))
(local disk (require :host.disk))
(local snapshot (require :host.snapshot))

(local folder "work/states/")

(local done-control 99)

(fn create-game []
  "At the choice of a club in a new English game."
  (let [game (driver.attach (setup.make-game))]
    (driver.start game)
    (each [_ number (ipairs [0 0 done-control 1])] (driver.press game number))
    (driver.type-text game "Fennel")
    game))

(fn reach-main-menu [created]
  "In the main menu on the first day, as the manager of Arsenal."
  (each [_ number (ipairs [0 1])] (driver.press created number))
  (driver.type-text created "Fennel")
  (driver.type-text created "Porter")
  (driver.press created done-control)
  (while (= "99" (table.concat (driver.list-numbers created) " "))      ; pages of news
    (driver.press created done-control))
  created)

(local main-menu "0 1 2 3 4 5 6")
(local go-on-control 0)
(local shirts-control 64)        ; the first shirt number, only there when a team has to be picked

(fn has-control? [game wanted]
  "Is there a control with this number?"
  (accumulate [found? false _ number (ipairs (driver.list-numbers game))]
    (or found? (= number wanted))))

(fn reach-match-day [game]
  "At the choice of a team for Arsenal's first match, away to Derby."
  (while (not (has-control? game shirts-control))
    (driver.press game (if (= main-menu (table.concat (driver.list-numbers game) " "))
                           go-on-control
                           done-control)))
  game)

(fn create-unattended []
  "On the first day of a new English game that has no human manager. A league's code as argument
makes the original leave out the questions about a slot, a name and a manager."
  (let [game (driver.attach (setup.make-game {:arguments "eng"}))]
    (driver.start game)
    (each [_ number (ipairs [0 0 done-control])] (driver.press game number))
    game))

;; How to get to each state, and the one to start from, if any.
(local recipes {:created {:make create-game}
                :main {:from :created :make reach-main-menu}
                :unattended {:make create-unattended}
                :match-day {:from :main :make reach-match-day}})

(fn restore [name ?options]
  "A machine in the state called `name`. `?options` are those of `setup.make-game`."
  (let [path (.. folder name)
        game (driver.attach (setup.make-game ?options))]
    (when (not (disk.exists? path))
      (print (.. "making the state " name ", up to a minute"))
      (os.execute (.. "mkdir -p " folder))
      (let [{: from : make} (. recipes name)]
        (snapshot.save (make (when from (restore from))) path)))
    (snapshot.restore game path)
    game))

{: restore : has-control?}
