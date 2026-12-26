;; controller.fnl -- Play the original with nothing but a game controller.
;;
;;     luajit port/test/run.lua controller

(local ffi (require :ffi))
(local controller (require :app.controller))
(local driver (require :test.driver))
(local setup (require :test.setup))
(local states (require :test.states))
(local controls (require :host.controls))
(local input (require :host.input))
(local text-field (require :host.text-field))
(local video (require :host.video))

(local first-club 0)
(local first-player 0)
(local done-control 99)
(local first-shirt 64)
(local most-steps 12)        ; more than it takes to get from any control to another

(fn connect [game]
  "A controller that works this game."
  (let [pointer {:x 320 :y 240 :buttons 0}
        send (fn [] (let [{: x : y : buttons} pointer]
                      (table.insert game.driver.script
                                    (fn [] (input.move-mouse game.input x y buttons)))))
        act-on-poll game.on-poll]
    (set game.on-poll (fn []
                        (text-field.report game)
                        (act-on-poll game)))
    (values (controller.make-controller
              {:list-controls (fn [] (controls.list-controls game.memory))
               :get-last-character (fn [] (text-field.get-last-character game.memory))
               :get-pointer (fn [] (values pointer.x pointer.y))
               :move (fn [x y]
                       (set (pointer.x pointer.y) (values x y))
                       (send))
               :set-button (fn [button down?]
                             (set pointer.buttons (if down? button 0))
                             (send))
               :send-key (fn [code] (input.press-key game.input code))})
            pointer)))

(fn tap [game gamepad ...]
  "Press and release buttons, one after another."
  (each [_ button (ipairs [...])]
    (controller.press gamepad button)
    (controller.release gamepad button)
    (driver.continue game)))

(fn on-control? [game pointer wanted]
  "Is the pointer on the control with this number?"
  (accumulate [on? false _ {: number : x : y : width : height}
               (ipairs (controls.list-controls game.memory))]
    (or on? (and (= number wanted) (<= x pointer.x) (< pointer.x (+ x width))
                 (<= y pointer.y) (< pointer.y (+ y height))))))

(fn walk [game gamepad pointer wanted ...]
  "Take steps in the given directions, again and again, until the pointer is on a control."
  (var steps 0)
  (while (not (on-control? game pointer wanted))
    (set steps (+ steps 1))
    (assert (<= steps most-steps) (.. "cannot get to control " wanted))
    (each [_ direction (ipairs [...])]
      (when (not (on-control? game pointer wanted)) (tap game gamepad direction)))))

(fn expect-text [game expected]
  "Raise unless the last typed character is this; nil if nothing should be typed."
  (let [?code (text-field.get-last-character game.memory)
        ?character (when ?code (if (= ?code 0) "" (string.char ?code)))]
    (when (not= ?character expected)
      (error (.. "typed " (tostring ?character) ", not " (tostring expected)) 0))))

(fn check-typing []
  "Choose a club and type the manager's first name."
  (let [game (states.restore :created)
        (gamepad pointer) (connect game)]
    (expect-text game nil)
    (walk game gamepad pointer first-club :dpleft :dpup)
    (tap game gamepad :a)
    (walk game gamepad pointer 1 :dpleft :dpdown)
    (tap game gamepad :a)
    (expect-text game "")
    (tap game gamepad :dpup)
    (expect-text game "A")
    (tap game gamepad :dpright :dpup :dpup)
    (expect-text game "c")
    (tap game gamepad :dpdown :dpdown :dpdown)
    (expect-text game "9")
    ;; Back to the first letter, down to 9 and up again.
    (tap game gamepad :dpleft :dpdown :dpup)
    (expect-text game "A")
    (tap game gamepad :a)
    (expect-text game "")                      ; the second name
    (tap game gamepad :dpright :dpright)
    (expect-text game "a")
    (tap game gamepad :dpleft)
    (expect-text game "A")))

(fn read-picture [game]
  "The picture, with the pointer out of the way."
  (let [size (* video.width video.height)
        pixels (ffi.new "uint8_t[?]" size)]
    (input.move-mouse game.input 0 0 0)
    (driver.continue game)
    (video.copy-picture game.memory pixels)
    (ffi.string pixels size)))

(fn check-dragging []
  "Give a player a shirt number. It has to look the same as when a mouse does it."
  (let [with-mouse (states.restore :match-day)
        game (states.restore :match-day)
        before (read-picture (states.restore :match-day))
        (gamepad pointer) (connect game)]
    (driver.drag with-mouse first-shirt first-player)
    (walk game gamepad pointer first-shirt :dpright :dpup)
    (controller.press gamepad :a)
    (driver.continue game)
    (walk game gamepad pointer first-player :dpleft :dpup)
    (controller.release gamepad :a)
    (driver.continue game)
    (let [picture (read-picture game)]
      (assert (not= picture before) "nothing was dragged")
      (assert (= picture (read-picture with-mouse)) "a drag ended differently"))))

(fn check-done []
  "B presses Done."
  (let [game (states.restore :match-day)
        gamepad (connect game)]
    (tap game gamepad :b)
    (assert (not (states.has-control? game first-shirt)) "Done was not pressed")))

(fn check-logos []
  "B leaves the logos, which have no control, for the front menu."
  (let [game (driver.attach (setup.make-game))
        _ (driver.boot game)
        gamepad (connect game)]
    (assert (= 0 (length (driver.list-numbers game))) "no logo")
    (tap game gamepad :b)
    (assert (states.has-control? game done-control) "still at the logos")))

(fn run []
  "Go through it all."
  (check-typing)
  (check-dragging)
  (check-done)
  (check-logos))

{: run}
