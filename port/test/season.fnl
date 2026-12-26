;; season.fnl -- The original plays a season with no human manager, as a record to compare with.
;;
;;     luajit port/test/run.lua season                  # record the months that are missing
;;     luajit port/test/run.lua season 1997-10          # play a month again: it has to be the same
;;     luajit port/test/run.lua season 1997-10-04       # list every random draw of a day
;;
;; Without a human manager, the original leaves each page and menu by itself. For each month,
;; `work/states/season` gets a snapshot of its first moment and, for each day, how many random
;; numbers were drawn and a checksum of who drew them. The whole season takes about 25 minutes.

(local compare (require :test.compare))
(local disk (require :host.disk))
(local layout (require :host.layout))
(local machine (require :host.machine))
(local memory (require :host.memory))
(local setup (require :test.setup))
(local snapshot (require :host.snapshot))
(local states (require :test.states))
(local unicorn (require :host.unicorn))

(local folder "work/states/season/")
(local first-month "1997-07")
(local last-month "1998-08")     ; the record ends where this month starts
(local day-at (+ layout.slide 0xA4496C))
(local month-at (+ layout.slide 0xA4496E))
(local year-at (+ layout.slide 0xA4496F))       ; since 1900
(local random (+ layout.slide 0x1E3C8))         ; the routine that draws a number below `eax`
(local clock-step 100)           ; milliseconds: pages stay for 2.5 s, so let the time fly

(fn read-date [game]
  "The date in the game, like 1997-08-31."
  (let [read (fn [address] (. game.memory.bytes address))]
    (string.format "%d-%02d-%02d" (+ 1900 (read year-at)) (read month-at) (read day-at))))

(fn get-month [date]
  "The month of a date."
  (date:sub 1 7))

(fn watch-draws [game on-draw]
  "Call `on-draw` with the caller's listing address and the limit of each random draw. Only a
machine that has not run yet can be watched: Unicorn does not look for new hooks in known code."
  (unicorn.add-hook game.cpu :code
                    (fn []
                      (let [stack (unicorn.get game.cpu :esp)
                            caller (- (memory.read-u32 game.memory stack) layout.slide)]
                        (on-draw caller (bit.band (unicorn.get game.cpu :eax) 0xFFFF))))
                    random random))

(fn play-until [game on-day finished?]
  "Go on until `finished?` accepts a new date; `on-day` gets the date that is over."
  (set game.clock.step clock-step)
  (var date (read-date game))
  (set game.on-poll (fn []
                      (let [now (read-date game)]
                        (when (not= now date)
                          (on-day date)
                          (set date now)
                          (when (finished? now) (machine.halt game :asked))))))
  (let [{: reason : message} (machine.resume game)]
    (when (not= reason :asked) (error (.. date ": " reason " " (or message "")) 0))
    date))

(fn start-month [month]
  "A new machine at the first moment of a month."
  (if (= month first-month) (states.restore :unattended)
      (let [game (setup.make-game)]
        (snapshot.restore game (.. folder month))
        game)))

(fn play-month [month]
  "Play a month; returns the machine, the date it got to and a line for each day."
  (let [game (start-month month)
        lines []]
    (var count 0)
    (var checksum 0)
    (watch-draws game (fn [caller limit]
                        (set count (+ count 1))
                        (set checksum (% (+ (* checksum 33) (* caller 7) limit) 0x100000000))))
    (let [date (play-until game
                           (fn [date]
                             (table.insert lines (string.format "%s %d %08x" date count checksum))
                             (set count 0)
                             (set checksum 0))
                           (fn [date] (not= (get-month date) month)))]
      (values game date lines))))

(fn record []
  "Record every month that is missing, from the first."
  (os.execute (.. "mkdir -p " folder))
  (var month first-month)
  (while (not= month last-month)
    (if (disk.exists? (.. folder month ".days"))
        (set month (disk.read-file (.. folder month ".next")))
        (let [began (os.clock)
              (game date lines) (play-month month)
              next-month (get-month date)]
          (snapshot.save game (.. folder next-month))
          (disk.write-file (.. folder month ".next") next-month)
          (disk.write-file (.. folder month ".days") (.. (table.concat lines "\n") "\n"))
          (print (string.format "%s: %d days, %d s" month (length lines) (- (os.clock) began)))
          (set month next-month)))))

(fn check-month [month]
  "Play a month again, and compare each day's draws, and at the end all memory but the stack."
  (let [(game date lines) (play-month month)
        recorded (disk.read-file (.. folder month ".days"))]
    (var day 0)
    (each [line (recorded:gmatch "[^\n]+")]
      (set day (+ day 1))
      (when (not= line (. lines day))
        (error (.. "recorded " line ", now " (tostring (. lines day))) 0)))
    ;; The record is from when routines still checked the stack, which left numbers of its own
    ;; in places that they had not used yet.
    (compare.compare-memory game (start-month (get-month date)) [(compare.find-stack game)])))

(fn list-draws [day]
  "Print the caller and the limit of each random draw of a day."
  (let [game (start-month (get-month day))]
    (var listing? (= (read-date game) day))
    (watch-draws game (fn [caller limit]
                        (when listing? (print (string.format "%x %d" caller limit)))))
    (play-until game (fn []) (fn [date]
                               (let [over? listing?]
                                 (set listing? (= date day))
                                 over?)))))

(fn run [?when]
  "Record, or play a month or a day of the record again."
  (if (not ?when) (record)
      (= (length ?when) (length first-month)) (check-month ?when)
      (list-draws ?when)))

{: run}
