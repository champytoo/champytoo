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
(local boxes [0 3 5 14 7 12 15 22 30 29 26 19 2 28 21 13])    ; of the player for each shirt, from 1
(local yes-control 1)
(local pitch-x 320)              ; no control is there
(local pitch-y 240)
(local clock-step 50)            ; milliseconds, ten times the usual: the match waits by the clock

(fn reach-match-day [game]
  "At the choice of a team for Arsenal's first match."
  (while (not (driver.has-control? game shirts-control))
    (driver.press game (if (= main-menu (table.concat (driver.list-numbers game) " "))
                           go-on-control
                           done-control)))
  game)

(fn play-match [game]
  "In Arsenal's first match, which a click has stopped after the kick-off. The team is picked by
dragging each number to the box of a player."
  (each [i control (ipairs boxes)] (driver.drag game (+ shirts-control i -1) control))
  (each [_ number (ipairs [done-control done-control yes-control])]     ; past the captain's page
    (driver.press game number))
  (set game.clock.step clock-step)
  (driver.press game done-control)                                      ; kick off
  (driver.click game pitch-x pitch-y)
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
                :match-day {:from :main :make reach-match-day}
                :in-match {:from :match-day :make play-match}})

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

{: restore : play-match}
