;; sorting.fnl -- The shortcut for sorting players has to leave what the original's loop leaves.
;;
;;     luajit port/test/run.lua sorting

(local compare (require :test.compare))
(local driver (require :test.driver))
(local setup (require :test.setup))
(local layout (require :host.layout))
(local memory (require :host.memory))
(local unicorn (require :host.unicorn))

;; Where each of the two sorts starts and ends, with the players at `ebp` and their number on the
;; stack.
(local sorts [[0x39EA6 0x39F03] [0x3A325 0x3A384]])
(local count-at 0x16E8)
(local frame-size 0x1800)
(local records 0x30000)
(local player-count 700)
(local record-size 10)
(local file-order-at 6)
(local file-order-step 37)          ; shares no factor with the number of players

(fn sort-players [game]
  "Sort players with random abilities by ability, then back, with a snapshot of both orders."
  (let [stack (- (unicorn.get game.cpu :esp) frame-size)]
    (math.randomseed 2)
    (for [address records (+ records (* record-size player-count) -1)]
      (set (. game.memory.bytes address) (math.random 0 255)))
    (for [i 0 (- player-count 1)]         ; each player has a place of their own in the file
      (memory.write-u16 game.memory (+ records (* i record-size) file-order-at)
                        (% (* i file-order-step) player-count)))
    (memory.write-u16 game.memory (+ stack count-at) player-count)
    (unicorn.put game.cpu :esp stack)
    (unicorn.put game.cpu :ebp records)
    (icollect [_ [start end] (ipairs sorts)]
      (let [?message (unicorn.run game.cpu (+ start layout.slide) (+ end layout.slide))]
        (assert (not ?message) ?message)
        (assert (= (unicorn.get game.cpu :eip) (+ end layout.slide)) "the sort did not end")
        (memory.read-string game.memory records (* record-size player-count))))))

(fn run []
  "Compare a machine with the shortcuts and one without."
  (let [quick (driver.attach (setup.make-game))
        slow (driver.attach (setup.make-game {:slow? true}))]
    (each [_ game (ipairs [quick slow])] (driver.start game))
    (let [quick-orders (sort-players quick)
          slow-orders (sort-players slow)]
      (each [i order (ipairs slow-orders)]
        (when (not= order (. quick-orders i)) (error (.. "sort " i " gives another order") 0))))
    (compare.compare-memory quick slow [])))

{: run}
