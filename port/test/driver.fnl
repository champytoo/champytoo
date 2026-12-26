;; driver.fnl -- Play the original by script: press a control, type, and wait until it waits.

(local machine (require :host.machine))
(local input (require :host.input))
(local controls (require :host.controls))

(local quiet-polls 30)      ; this many polls with nothing to do mean that it waits for the player
(local polls-per-step 3)

(fn act-on-poll [game]
  "Do the next step of the script, or stop once the program has nothing left to do."
  (let [{: script} game.driver]
    (set game.driver.polls (+ game.driver.polls 1))
    (when (and (not game.input.interrupted) (= 0 (length game.input.events)))
      (if (< 0 (length script))
          (when (<= polls-per-step game.driver.polls)
            ((table.remove script 1))
            (set game.driver.polls 0))
          (< quiet-polls game.driver.polls)
          (do (set game.driver.polls 0)
              (machine.halt game :asked))))))

(fn attach [game]
  "Let the script drive `game`."
  (set game.driver {:script [] :polls 0})
  (set game.on-poll act-on-poll)
  game)

(fn expect-waiting [ending]
  "Raise unless the run ended because the program waits for the player."
  (when (not= ending.reason :asked)
    (error (.. ending.reason ": " (or ending.message "")) 0)))

(fn continue [game]
  "Go on until the program waits again."
  (expect-waiting (machine.resume game)))

(fn click [game x y ?button]
  "Click at a place on the picture: button 1, or `?button`."
  (each [_ buttons (ipairs [0 (or ?button 1) 0])]
    (table.insert game.driver.script (fn [] (input.move-mouse game.input x y buttons))))
  (continue game))

(fn boot [game]
  "Boot, up to the first logo."
  (expect-waiting (machine.boot game)))

(fn start [game]
  "Boot, and leave the logos with a click, up to the front menu."
  (boot game)
  (click game 320 240))

(fn get-middle [{: x : y : width : height}]
  "The middle of a control."
  (values (+ x (math.floor (/ width 2))) (+ y (math.floor (/ height 2)))))

(fn find-middle [game number]
  "The middle of the control with this number."
  (let [found (icollect [_ control (ipairs (controls.list-controls game.memory))]
                (when (= control.number number) control))]
    (get-middle (assert (. found 1) (.. "no control " number " here")))))

(fn press [game number ?button]
  "Click in the middle of the control with this number."
  (let [(x y) (find-middle game number)]
    (click game x y ?button)))

(fn drag-to [game from-x from-y to-x to-y ?button]
  "Drag from one place to another with button 1 or `?button`, and wait until that is done."
  (let [button (or ?button 1)]
    (each [_ [x y buttons] (ipairs [[from-x from-y 0] [from-x from-y button] [to-x to-y button]
                                    [to-x to-y button] [to-x to-y 0]])]
      (table.insert game.driver.script (fn [] (input.move-mouse game.input x y buttons)))))
  (continue game))

(fn hold [game number]
  "Press the control with this number, and do not let go until all is quiet again."
  (let [(x y) (find-middle game number)]
    (each [_ buttons (ipairs [0 1])]
      (table.insert game.driver.script (fn [] (input.move-mouse game.input x y buttons))))
    (continue game)
    (table.insert game.driver.script (fn [] (input.move-mouse game.input x y 0)))
    (continue game)))

(fn drag [game from to ?button]
  "Drag the control numbered `from` onto the one numbered `to`, and wait until it has landed."
  (let [(from-x from-y) (find-middle game from)
        (to-x to-y) (get-middle (controls.read-control game.memory to))]     ; it may only wake now
    (drag-to game from-x from-y to-x to-y ?button)))

(fn type-text [game text]
  "Type `text` and press Enter."
  (each [character (text:gmatch ".")] (input.press-key game.input (character:byte)))
  (input.press-key game.input 0x1C0D)
  (continue game))

(fn list-numbers [game]
  "The numbers of the controls on the screen."
  (icollect [_ {: number} (ipairs (controls.list-controls game.memory))] number))

(fn has-control? [game wanted]
  "Is there a control with this number?"
  (accumulate [found? false _ number (ipairs (list-numbers game)) &until found?]
    (= number wanted)))

(fn draggable? [game number]
  "Is there a control with this number that can be dragged?"
  (and (has-control? game number) (controls.draggable? game.memory number)))

{: attach
 : boot
 : start
 : continue
 : click
 : find-middle
 : press
 : hold
 : drag
 : drag-to
 : type-text
 : list-numbers
 : has-control?
 : draggable?}
