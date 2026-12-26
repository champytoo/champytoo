;; saving.fnl -- Save, quit, start again and restore: the game has to be the one that was saved.
;;
;;     luajit port/test/run.lua saving
;;
;; The restored game is saved again, and that has to give the same files. It takes two rounds: the
;; original saves the first two of a club's seven names in the wrong order, so that each restoring
;; swaps them. Nothing reads those two.

(local disk (require :host.disk))
(local driver (require :test.driver))
(local layout (require :host.layout))
(local setup (require :test.setup))
(local states (require :test.states))

(local main-menu "0 1 2 3 4 5 6")
(local options-control 6)
(local save-control 0)
(local yes-control 1)
(local restore-control 4)
(local done-control 99)
(local heap-size 0x1000000)
(local round-count 2)
(local names-file "nmdata1.s16")
(local kind-at 4)                ; in a name's record
(local count-at 11)
(local text-kind 5)

(fn save-game [game]
  "Save from the main menu; the game then asks whether to quit."
  (driver.press game options-control)
  (driver.press game save-control))

(fn read-files [game]
  "Everything the game has written, by name."
  (let [folder game.disk.written-folder]
    (collect [_ name (pairs (disk.list-names folder))]
      (values name (disk.read-file (.. folder "/" name))))))

(fn quit [game]
  "Say yes to quitting, leave the page that thanks the player, and expect the program to end."
  (driver.press game yes-control)
  (let [(ok? message) (pcall driver.press game done-control)]
    (assert (and (not ok?) (= game.ending.reason :exit))
            (.. "it did not quit: " (tostring message)))))

(fn read-number [text at]
  "The four bytes from `at` as a number, or 0 past the end."
  (let [(one two three four) (text:byte at (+ at 3))]
    (if four (+ one (* 0x100 two) (* 0x10000 three) (* 0x1000000 four)) 0)))

(fn address? [text at]
  "Do the four bytes from `at` hold the address of something the game allocated?"
  (let [number (read-number text at)]
    (and (<= layout.heap number) (< number (+ layout.heap heap-size)))))

(fn same-but-for-address? [one other at]
  "Is the byte at `at` part of an address in both texts?"
  (faccumulate [found? false start (math.max 1 (- at 3)) at]
    (or found? (and (address? one start) (address? other start)))))

(fn respell [data]
  "`data` with one spelling for a name that has two. The original looks names up without regard to
capitals, so one of the two players called this gets the other's spelling."
  (pick-values 1 (data:gsub "de Souza" "De Souza")))

(fn blank-use-counts [names]
  "The saved table of names without the use counts of the commentary's texts, which are counted once
more with each restoring. Each name is its length, its text and a record that ends in the count."
  (let [pieces []]
    (var at 5)                   ; after the number of names
    (for [_ 1 (read-number names 1)]
      (let [record (+ at 2 (names:byte at) (* 0x100 (names:byte (+ at 1))))
            count (+ record count-at)
            text? (= text-kind (names:byte (+ record kind-at)))]
        (table.insert pieces (names:sub at (- count 1)))
        (table.insert pieces (if text? "--" (names:sub count (+ count 1))))
        (set at (+ count 2))))
    (.. (table.concat pieces) (names:sub at))))

(fn prepare [name data]
  "The contents of a saved file without what the original is known to change."
  (if (= name names-file) (blank-use-counts data) (respell data)))

(fn compare-files [saved again]
  "Raise at the first real difference. The original saves addresses too, and those change."
  (each [name data (pairs saved)]
    (let [one (prepare name data)
          other (prepare name (. again name))]
      (assert (= (length one) (length other)) (.. name " has another size after restoring"))
      (when (not= one other)
        (for [at 1 (length one)]
          (when (and (not= (one:byte at) (other:byte at))
                     (not (same-but-for-address? one other at)))
            (error (string.format "%s differs at %x after restoring" name (- at 1)) 0)))))))

(fn start-again [game]
  "Quit, start the program again and restore what was saved."
  (quit game)
  (let [other (driver.attach (setup.make-game {:written-folder game.disk.written-folder}))]
    (driver.start other)
    (driver.press other restore-control)
    (assert (= main-menu (table.concat (driver.list-numbers other) " ")) "no main menu")
    other))

(fn run []
  "Go through it all."
  (var game (states.restore :main))
  (save-game game)
  (let [saved (read-files game)]
    (for [_ 1 round-count]
      (set game (start-again game))
      (save-game game))
    (compare-files saved (read-files game))))

{: run}
