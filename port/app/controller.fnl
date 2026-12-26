;; controller.fnl -- Playing with a game controller.
;;
;; The directions jump from control to control and the left stick moves the pointer freely. A and X
;; are the mouse buttons, so holding A while moving drags. B and Start press the screen's Done, or
;; click where nothing can be chosen, as on the logos.
;; While a text is typed, up and down change its last letter, right adds one, left takes one away, A
;; accepts the text and B gives up.

(local letters (require :app.letters))
(local navigation (require :app.navigation))

(local directions {:dpleft :left :dpright :right :dpup :up :dpdown :down})
(local mouse-buttons {:a 1 :x 2})
(local done-buttons {:b true :start true})
(local done-control 99)
(local enter 0x1C0D)
(local escape 0x011B)
(local backspace 0x0E08)

(local first-repeat 0.35)    ; seconds that a direction is held before it repeats
(local next-repeat 0.09)
(local dead-zone 0.2)        ; a stick that far from its middle still rests
(local stick-speed 500)      ; pixels of the picture a second, with the stick all the way

(fn make-controller [actions]
  "A controller at rest. `actions` does what it asks: `list-controls`, `get-pointer` and
`get-last-character` answer; `move` and `set-button` work the mouse, `send-key` a key."
  {: actions :stick {:x 0 :y 0}})

(fn jump-to [{: actions} control]
  "Put the pointer in the middle of a control."
  (actions.move (navigation.get-middle control)))

(fn go [{: actions &as controller} direction]
  "Jump to the next control in a direction."
  (let [(x y) (actions.get-pointer)
        ?control (navigation.find-next (actions.list-controls) x y direction)]
    (when ?control (jump-to controller ?control))))

(fn replace-letter [{: actions &as controller} last-character step]
  "Put another letter in the place of the last one, with the same case."
  (let [?capital? (letters.get-case last-character)]
    (when (not= nil ?capital?) (set controller.capital? ?capital?))
    (when (= last-character 0) (set controller.capital? true))
    (when (< 0 last-character) (actions.send-key backspace))
    (actions.send-key (letters.get-next last-character step controller.capital?))))

(fn add-letter [{: actions &as controller} last-character]
  "Add a letter, a capital at the start of a word."
  (set controller.capital? (letters.starts-word? last-character))
  (actions.send-key (letters.get-next 0 1 controller.capital?)))

(fn change-text [{: actions &as controller} direction last-character]
  "Change the text that is being typed."
  (case direction
    :up (replace-letter controller last-character 1)
    :down (replace-letter controller last-character -1)
    :left (actions.send-key backspace)
    :right (add-letter controller last-character)))

(fn act-on-direction [{: actions &as controller} direction]
  "Do what a direction means now."
  (let [?last-character (actions.get-last-character)]
    (if ?last-character (change-text controller direction ?last-character)
        (go controller direction))))

(fn click [actions]
  "Press and release the left mouse button."
  (actions.set-button 1 true)
  (actions.set-button 1 false))

(fn finish-screen [{: actions &as controller}]
  "Press the screen's Done, if it has one. A screen without any control is left with a click."
  (let [controls (actions.list-controls)]
    (when (= 0 (length controls)) (click actions))
    (each [_ control (ipairs controls)]
      (when (= control.number done-control)
        (jump-to controller control)
        (click actions)))))

(fn press [{: actions &as controller} button]
  "A button went down."
  (let [typing? (not= nil (actions.get-last-character))
        ?direction (. directions button)
        ?mouse-button (. mouse-buttons button)]
    (if ?direction (do (set controller.held ?direction)
                       (set controller.repeat-in first-repeat)
                       (act-on-direction controller ?direction))
        (and typing? (or (= button :a) (= button :start))) (actions.send-key enter)
        (and typing? (= button :b)) (actions.send-key escape)
        ?mouse-button (actions.set-button ?mouse-button true)
        (. done-buttons button) (finish-screen controller))))

(fn release [{: actions &as controller} button]
  "A button came up."
  (when (= controller.held (. directions button)) (set controller.held nil))
  (when (. mouse-buttons button) (actions.set-button (. mouse-buttons button) false)))

(fn move-stick [controller axis value]
  "The left stick is now at `value`, -1 to 1, along `axis`: `:x` or `:y`."
  (set (. controller.stick axis) value))

(fn let-go [controller]
  "The controller is gone: nothing is held any more."
  (set controller.held nil)
  (set controller.stick {:x 0 :y 0})
  (each [_ button (pairs mouse-buttons)] (controller.actions.set-button button false)))

(fn repeat-direction [controller seconds]
  "Go on in a direction that is held."
  (when controller.held
    (set controller.repeat-in (- controller.repeat-in seconds))
    (when (<= controller.repeat-in 0)
      (set controller.repeat-in next-repeat)
      (act-on-direction controller controller.held))))

(fn follow-stick [{: actions : stick} seconds]
  "Move the pointer the way the stick points, faster the further it is pushed."
  (let [push (math.min 1 (math.sqrt (+ (* stick.x stick.x) (* stick.y stick.y))))]
    (when (< dead-zone push)
      (let [(x y) (actions.get-pointer)
            distance (* stick-speed push seconds)]
        (actions.move (+ x (* stick.x distance)) (+ y (* stick.y distance)))))))

(fn update [controller seconds]
  "`seconds` have gone by."
  (repeat-direction controller seconds)
  (follow-stick controller seconds))

{: make-controller : press : release : move-stick : let-go : update}
