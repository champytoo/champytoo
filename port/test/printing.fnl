;; printing.fnl -- `Print` on a league table has to leave the game as it was.
;;
;;     luajit port/test/run.lua printing

(local driver (require :test.driver))
(local states (require :test.states))

(local way-to-table [1 2 0 3])   ; competitions, English, Premier Division, league table
(local print-control 0)

(fn run []
  "Open a league table and print it."
  (let [game (states.restore :main)]
    (each [_ number (ipairs way-to-table)] (driver.press game number))
    (let [before (table.concat (driver.list-numbers game) " ")]
      (driver.press game print-control)
      (assert game.printer-asked? "that was not the way to a table")
      (assert (= before (table.concat (driver.list-numbers game) " ")) "the page is gone"))))

{: run}
