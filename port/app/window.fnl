;; window.fnl -- The app: LÖVE's callbacks, passing input to the original and showing its picture.

(local settings (require :app.settings))
(local original (require :app.original))
(local picture (require :app.picture))
(local keyboard (require :app.keyboard))
(local controller (require :app.controller))
(local check (require :app.check))

(local busy-after 0.25)      ; seconds without a request for input before the pointer says "busy"
(local most-patience 5)      ; seconds to wait for the original when the player leaves
(local button-bits {1 1 2 2})

(local stick-axes {:leftx :x :lefty :y})

(local state {:pointer {:x 320 :y 240 :buttons 0}})

(fn report [text]
  "Print a line in the terminal."
  (io.stderr:write text "\n"))

(fn leave [code]
  "End the app at once: the original's thread may be in the middle of a long computation."
  (os.exit code))

(fn send-pointer []
  "Tell the original where the pointer is and which buttons are down."
  (when state.game
    (let [{: x : y : buttons} state.pointer]
      (original.send-mouse state.game (math.floor x) (math.floor y) buttons))))

(fn move-pointer [x y]
  "Put the pointer at a place on the picture."
  (let [(inside-x inside-y) (picture.keep-inside x y)]
    (set state.pointer.x inside-x)
    (set state.pointer.y inside-y)
    (send-pointer)))

(fn set-button [button down?]
  "A mouse button, given as its bit, or what stands for it went down or came up."
  (let [{: buttons} state.pointer]
    (set state.pointer.buttons (if down? (bit.bor buttons button)
                                   (bit.band buttons (bit.bnot button))))
    (send-pointer)))

(fn make-controller []
  "A game controller that works the pointer and the keyboard of the original."
  (controller.make-controller
    {:list-controls (fn [] (original.list-controls state.game))
     :get-last-character (fn [] (original.get-last-character state.game))
     :get-pointer (fn [] (values state.pointer.x state.pointer.y))
     :move move-pointer
     : set-button
     :send-key (fn [code] (original.send-key state.game code))}))

(fn love.load []
  "Start the original, or say what is missing."
  (let [options (settings.get-options)]
    (set state.problem options.problem)
    (when options.problem (report options.problem))
    (when (not options.problem)
      (set state.game (original.start options))
      (set state.controller (make-controller)))
    (if (settings.has-argument? "--check")
        (if options.problem (leave 1) (check.start state.game))
        (do (set state.picture (picture.make-picture settings.read-game-font))
            (love.keyboard.setTextInput true)          ; LÖVE 12 reports no typing without this
            (love.keyboard.setKeyRepeat true)))))

(fn read-news []
  "Print what the original reports, and leave when it has ended."
  (var ?news (original.take-news state.game))
  (while ?news
    (case ?news.kind
      :log (report ?news.text)
      :ended (do (when (= ?news.reason :failed)
                   (report (.. ?news.message "\nTo start without the autosave, add --no-resume.")))
                 (leave (if (= ?news.reason :failed) 1 0))))
    (set ?news (original.take-news state.game))))

(fn show-pointer []
  "The original draws its own pointer; while it computes that stands still, so show a busy one."
  (let [busy? (< busy-after (original.get-silence state.game))]
    (when (not= busy? state.busy?)
      (set state.busy? busy?)
      (love.mouse.setCursor (when busy? (love.mouse.getSystemCursor :wait)))
      (love.mouse.setVisible busy?))))

(fn love.update [seconds]
  "Keep up with the original."
  (when (and state.leave-by (< state.leave-by (love.timer.getTime))) (leave 0))
  (when state.game
    (read-news)
    (if state.picture
        (do (controller.update state.controller seconds)
            (show-pointer)
            (picture.update state.picture state.game))
        (check.update leave))))

(fn love.draw []
  "Show the original's picture, or what is missing."
  (if state.problem
      (love.graphics.printf state.problem 40 40 (- (love.graphics.getWidth) 80))
      (picture.draw state.picture (when (not state.busy?) state.pointer))))

(fn love.mousemoved [x y]
  "The mouse moved."
  (move-pointer (picture.window->picture x y (love.graphics.getDimensions))))

(fn love.mousepressed [x y button]
  "A mouse button went down."
  (love.mousemoved x y)
  (set-button (or (. button-bits button) 0) true))

(fn love.mousereleased [x y button]
  "A mouse button came up."
  (love.mousemoved x y)
  (set-button (or (. button-bits button) 0) false))

(fn love.gamepadpressed [_ button]
  "A button of the game controller went down."
  (when state.controller (controller.press state.controller button)))

(fn love.gamepadreleased [_ button]
  "A button of the game controller came up."
  (when state.controller (controller.release state.controller button)))

(fn love.gamepadaxis [_ axis value]
  "A stick of the game controller moved."
  (when (and state.controller (. stick-axes axis))
    (controller.move-stick state.controller (. stick-axes axis) value)))

(fn love.joystickremoved []
  "The game controller was switched off or unplugged."
  (when state.controller (controller.let-go state.controller)))

(fn toggle-fullscreen []
  "Fill the screen, or go back to a window."
  (love.window.setFullscreen (not (love.window.getFullscreen)) :desktop))

(fn save-picture []
  "Save what the window shows in LÖVE's save folder."
  (love.graphics.captureScreenshot (os.date "picture-%Y%m%d-%H%M%S.png")))

(fn switch-picture []
  "Compare the painted picture with the original's own pixels."
  (picture.switch state.picture))

(local app-keys {:f9 switch-picture :f11 toggle-fullscreen :f12 save-picture})

(fn love.keypressed [key]
  "Alt+Enter and F11 fill the screen, F9 shows the original's own pixels, F12 saves a picture;
other keys go to the original."
  (let [option? (love.keyboard.isDown :lalt :ralt)
        ?action (if (and option? (= key :return)) toggle-fullscreen (. app-keys key))
        ?code (keyboard.key->code key)]
    (if ?action (?action)
        (and ?code state.game) (original.send-key state.game ?code))))

(fn love.textinput [text]
  "A character was typed."
  (let [?code (keyboard.text->code text)]
    (when (and ?code state.game) (original.send-key state.game ?code))))

(fn love.quit []
  "The window was closed. The first time, stay until the game is kept, but not for long."
  (when (or state.leave-by (not state.game)) (leave 0))
  (set state.leave-by (+ (love.timer.getTime) most-patience))
  (original.ask-to-leave state.game)
  true)

(fn love.threaderror [_ message]
  "The original's thread broke."
  (report message)
  (leave 1))

(fn love.errorhandler [message]
  "Something in the app broke: say so in the terminal, and never wait in a window."
  (report (debug.traceback message 2))
  (leave 1))
