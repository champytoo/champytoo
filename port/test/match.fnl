;; match.fnl -- Pick a team and play a match from the kick-off to full time.
;;
;;     luajit port/test/run.lua match

(local driver (require :test.driver))
(local states (require :test.states))

(local done-control 99)
(local yes-control 1)
(local first-shirt 64)           ; the control of shirt number 1; the others follow
;; The box of the player who gets each shirt, from 1.
(local boxes [0 3 5 14 7 12 15 22 30 29 26 19 2 28 21 13])
(local last-player-control 45)   ; on the page of ratings, and never there during play
(local pitch-x 320)              ; no control is there
(local pitch-y 240)
(local clock-step 50)            ; milliseconds, ten times the usual: the match waits by the clock
(local most-waits 2000)          ; many more than half a match takes

(fn pick-team [game]
  "Drag each shirt number to a player."
  (each [i control (ipairs boxes)]
    (driver.drag game (+ first-shirt i -1) control)))

(fn start-match [game]
  "Confirm the team, past the page that names a captain, and get to the kick-off."
  (driver.press game done-control)
  (driver.press game done-control)
  (driver.press game yes-control))

(fn finish-half [game]
  "Wait for the page that comes after the half."
  (var waits 0)
  (while (not (states.has-control? game last-player-control))
    (set waits (+ waits 1))
    (assert (< waits most-waits) "the match does not end")
    (driver.continue game)))

(fn interrupt [game]
  "Kick off and click during play, which opens the same page; then go on."
  (driver.press game done-control)
  (driver.click game pitch-x pitch-y)
  (assert (states.has-control? game last-player-control) "a click does not stop the match")
  (driver.press game done-control))

(fn run []
  "Go through it all."
  (let [game (states.restore :match-day)]
    (set game.clock.step clock-step)
    (pick-team game)
    (start-match game)
    (interrupt game)
    (finish-half game)
    (driver.press game done-control)
    (driver.press game done-control)           ; kick off again
    (finish-half game)
    (driver.press game done-control)
    (assert (not (states.has-control? game last-player-control)) "still in the match")))

{: run}
