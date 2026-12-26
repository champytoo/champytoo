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

;; How to get to each state, and the one to start from, if any.
(local recipes {:created {:make create-game}
                :main {:from :created :make reach-main-menu}})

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

{: restore}
