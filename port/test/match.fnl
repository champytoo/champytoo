;; match.fnl -- Pick a team and play a match from the kick-off to full time.
;;
;;     luajit port/test/run.lua match

(local driver (require :test.driver))
(local states (require :test.states))

(local done-control 99)
(local last-player-control 45)   ; on the page of ratings, and never there during play
(local most-waits 2000)          ; many more than half a match takes

(fn finish-half [game]
  "Wait for the page that comes after the half."
  (var waits 0)
  (while (not (driver.has-control? game last-player-control))
    (set waits (+ waits 1))
    (assert (< waits most-waits) "the match does not end")
    (driver.continue game)))

(fn run []
  "Go through it all."
  (let [game (states.play-match (states.restore :match-day))]
    (assert (driver.has-control? game last-player-control) "a click does not stop the match")
    (driver.press game done-control)
    (finish-half game)
    (driver.press game done-control)
    (driver.press game done-control)           ; kick off again
    (finish-half game)
    (driver.press game done-control)
    (assert (not (driver.has-control? game last-player-control)) "still in the match")))

{: run}
