;; clock.fnl -- The program's time: the player's clock, or one that moves when looked at.

(local memory (require :host.memory))
(local layout (require :host.layout))

(local milliseconds-per-look 5)     ; what a look costs when no real clock is given
(local ticks-per-second 18.2065)
(local seconds-per-day 86400)

(fn make-clock [start ?get-seconds]
  "A clock starting at `start`, seconds since 1970 in the player's own time zone. It follows
`?get-seconds` if given; without, every look moves it by `step`, so that a run can be repeated."
  {: start
   :milliseconds 0
   :step milliseconds-per-look
   :get-seconds ?get-seconds
   :began (when ?get-seconds (?get-seconds))})

(fn look [clock guest]
  "Move the clock on and show the time in the BIOS tick counter."
  (set clock.milliseconds
       (if clock.get-seconds
           (math.floor (* 1000 (- (clock.get-seconds) clock.began)))
           (+ clock.milliseconds clock.step)))
  (let [seconds (+ (% clock.start seconds-per-day) (/ clock.milliseconds 1000))]
    (memory.write-u32 guest layout.ticks (math.floor (* seconds ticks-per-second)))))

(fn read-date [clock]
  "The date and time as a table of fields, with `:hundredths` of a second."
  (let [date (os.date "!*t" (+ clock.start (math.floor (/ clock.milliseconds 1000))))]
    (set date.hundredths (math.floor (/ (% clock.milliseconds 1000) 10)))
    date))

(fn resume-at [clock milliseconds]
  "Go on from `milliseconds`, the point a snapshot was taken at."
  (set clock.milliseconds milliseconds)
  (when clock.get-seconds (set clock.began (- (clock.get-seconds) (/ milliseconds 1000)))))

{: make-clock : look : read-date : resume-at}
