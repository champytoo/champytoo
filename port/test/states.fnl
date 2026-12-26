;; states.fnl -- Snapshots that tests start from, made when they are first needed.

(local driver (require :test.driver))
(local setup (require :test.setup))
(local disk (require :host.disk))
(local snapshot (require :host.snapshot))

(local folder "work/states/")

;; How to get to each state from the one before it: at the choice of a club in a new English game.
(local recipes {:created (fn []
                           (let [game (driver.attach (setup.make-game))]
                             (driver.start game)
                             (each [_ number (ipairs [0 0 99 1])] (driver.press game number))
                             (driver.type-text game "Fennel")
                             game))})

(fn restore [name ?options]
  "A machine in the state called `name`. `?options` are those of `setup.make-game`."
  (let [path (.. folder name)
        game (driver.attach (setup.make-game ?options))]
    (when (not (disk.exists? path))
      (print (.. "making the state " name ", about a minute"))
      (os.execute (.. "mkdir -p " folder))
      (snapshot.save ((. recipes name)) path))
    (snapshot.restore game path)
    game))

{: restore}
