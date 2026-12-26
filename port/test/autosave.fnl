;; autosave.fnl -- Going on from an autosave has to be the same as never having stopped.
;;
;;     luajit port/test/run.lua autosave

(local autosave (require :app.autosave))
(local compare (require :test.compare))
(local driver (require :test.driver))
(local setup (require :test.setup))
(local states (require :test.states))
(local disk (require :host.disk))

(local main-menu "0 1 2 3 4 5 6")
(local go-on-control 0)
(local no-control 0)
(local done-control 99)
(local most-days 2)
(local options-control 6)
(local save-control 0)
(local long-time 100000)         ; seconds
(local other-slot "pldata2.s16")
(local own-save "gndata1.s16")

(fn read-files [folder]
  "Everything written so far, by name."
  (collect [_ name (pairs (disk.list-names folder))]
    (values name (disk.read-file (.. folder "/" name)))))

(fn compare-files [one other]
  "Raise at the first file that differs."
  (each [name data (pairs one)]
    (assert (= data (. other name)) (.. name " differs"))))

(fn start-again [kept folder]
  "A new machine, and whether it goes on from the autosave."
  (let [game (driver.attach (setup.make-game {:written-folder folder}))]
    (values game (autosave.restore kept game))))

(fn check-moment [kept now game]
  "It is time to save after a while, or when the player has saved."
  (assert (not (autosave.due? kept game)) "due at once")
  (set now.seconds long-time)
  (assert (autosave.due? kept game) "never due")
  (autosave.save kept game)
  (assert (not (autosave.due? kept game)) "due again at once")
  (driver.press game options-control)
  (driver.press game save-control)
  (assert (autosave.due? kept game) "not due after the player saved")
  (autosave.save kept game))

(fn play-on [game]
  "Do not quit, then leave each page and menu until some days have gone by."
  (driver.press game no-control)
  (var days 0)
  (while (< days most-days)
    (let [menu? (= main-menu (table.concat (driver.list-numbers game) " "))]
      (driver.press game (if menu? go-on-control done-control))
      (when menu? (set days (+ days 1))))))

(fn check-going-on [kept game]
  "Play on, start again from the autosave, play the same: everything has to be the same."
  (let [folder game.disk.written-folder]
    (play-on game)
    (disk.write-file (.. folder "/" other-slot) "changed since")
    (let [files (read-files folder)
          (other resumed?) (start-again kept folder)]
      (assert resumed? "it does not go on")
      (play-on other)
      (compare.compare-memory game other [])
      (compare-files files (read-files folder)))))

(fn check-refusals [kept folder]
  "No autosave is used that would replace another save, or that was set aside, or is broken."
  (let [path (.. folder "/" own-save)
        saved (disk.read-file path)
        goes-on? (fn [] (select 2 (start-again kept folder)))]
    (disk.write-file path (.. saved "newer"))
    (assert (not (goes-on?)) "it would replace a newer save")
    (disk.write-file path saved)
    (assert (goes-on?) "it does not go on after all")
    (autosave.set-aside kept)
    (assert (not (goes-on?)) "it goes on from what was set aside")
    (disk.write-file kept.path "no snapshot")
    (assert (not (goes-on?)) "it goes on from a broken file")))

(fn run []
  "Go through it all."
  (let [now {:seconds 0}
        game (states.restore :main)
        folder game.disk.written-folder
        kept (autosave.make-autosave (.. (setup.make-folder) "/autosave") (fn [] now.seconds))]
    (disk.write-file (.. folder "/" other-slot) "another game")
    (autosave.save kept (states.restore :created))
    (assert (not (disk.exists? kept.path)) "saved without a game")
    (check-moment kept now game)
    (check-going-on kept game)
    (check-refusals kept folder)))

{: run}
