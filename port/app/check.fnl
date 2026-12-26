;; check.fnl -- What `--check` does: the app without a window has to reach New Game and come back.

(local original (require :app.original))
(local controls (require :host.controls))

(local time-limit 20)        ; seconds
(local steps [{:name :front :expected "0 4 5 6 7 99" :press 0}
              {:name :leagues :expected "0 1 2 3 4 5 6 7 8 99" :press 0}
              {:name :slots :expected "1 2 3 4 5 6 7 99"}])

(local state {:step 1})

(fn start [game]
  "Check this running original."
  (set state.game game)
  (set state.began (love.timer.getTime)))

(fn describe-controls [found]
  "The controls' numbers as one text."
  (table.concat (icollect [_ {: number} (ipairs found)] number) " "))

(fn click-at [x y]
  "Press and release the mouse at a place of the picture."
  (each [_ buttons (ipairs [0 1 0])] (original.send-mouse state.game x y buttons)))

(fn click [number found]
  "Press and release the mouse on the control with this number."
  (each [_ control (ipairs found)]
    (when (= control.number number)
      (click-at (+ control.x (math.floor (/ control.width 2)))
                (+ control.y (math.floor (/ control.height 2)))))))

(fn update [leave]
  "Take the next step once its screen is there; `leave` with an exit code when done or too late."
  (let [found (controls.list-controls state.game.memory)
        {: name : expected : press} (. steps state.step)]
    (if (< time-limit (- (love.timer.getTime) state.began))
        (do (print (.. "check failed at " name ": controls " (describe-controls found)))
            (leave 1))
        (= 0 (length found))
        (click-at 1 1)                                ; leave the logos; no control is ever there
        (= expected (describe-controls found))
        (do (when press (click press found))
            (when (= name :leagues) (click 99 found))
            (set state.step (+ state.step 1))
            (when (< (length steps) state.step)
              (print "ok: the app reached New Game")
              (leave 0))))))

{: start : update}
