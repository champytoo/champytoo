;; original-loop.fnl -- The original's own thread: run it, hand it input, and let it rest when idle.

(local ffi (require :ffi))
(local autosave (require :app.autosave))
(local drawing (require :host.drawing))
(local machine (require :host.machine))
(local input (require :host.input))
(local memory (require :host.memory))
(local layout (require :host.layout))
(local video (require :host.video))
(local text-field (require :host.text-field))

(local busy-gap 0.002)       ; seconds: requests closer than this mean that the program only waits
(local patience 20)          ; that many such requests in a row, and it may rest
(local picture-gap 0.004)    ; seconds between pictures for the window: it shows 60 to 120 a second
(local longest-wait 0.1)     ; seconds: during a long computation show what is drawn this often
(local rest-time 0.004)      ; seconds of rest, cut short by any input

(fn act [game message]
  "Do what one message from the window asks."
  (case message.kind
    :leave (set game.leaving? true)
    :mouse (input.move-mouse game.input message.x message.y message.buttons)
    :key (input.press-key game.input message.code)))

(fn make-watch []
  "Notes how soon after each other requests of one kind come."
  {:last-at 0 :in-a-row 0})

(fn only-waiting? [watch]
  "Has the program done nothing but this for a while?"
  (let [soon? (< (- (love.timer.getTime) watch.last-at) busy-gap)]
    (set watch.in-a-row (if soon? (+ watch.in-a-row 1) 0))
    (< patience watch.in-a-row)))

(fn hand-over [game]
  "Give the window the commands to draw what is new."
  (set game.handed-at (love.timer.getTime))
  (when (< 0 (length game.commands))
    (game.drawings:push game.commands)
    (set game.commands [])))

(fn note-drawing [game command]
  "The program draws something."
  (table.insert game.commands command)
  (when (and (= command.surface :screen)
             (< longest-wait (- (love.timer.getTime) game.handed-at)))
    (hand-over game)))

(fn report-pause [game]
  "The program has finished drawing and is not in the middle of a long computation: hand the window
the picture. Taken at any other moment it could be half drawn."
  (memory.write-u32 game.memory layout.beat (+ 1 (memory.read-u32 game.memory layout.beat)))
  (let [now (love.timer.getTime)]
    (when (< picture-gap (- now game.shown-at))
      (set game.shown-at now)
      (hand-over game)
      (game.while-alone (fn [] (video.copy-screen game.memory game.screen))))))

(fn take-message [game channel]
  "The next message; an idle program waits a moment for one, so that it does not use a whole core."
  (let [?message (if (and (only-waiting? game.polls) (= 0 (length game.input.events)))
                     (channel:demand rest-time)
                     (channel:pop))]
    (set game.polls.last-at (love.timer.getTime))
    ?message))

(fn rest-between-looks [game]
  "The program reads the clock. During a match it waits that way, without asking for input."
  (when (only-waiting? game.looks)
    (report-pause game)
    (love.timer.sleep rest-time))
  (set game.looks.last-at (love.timer.getTime)))

(fn make-poll [channel]
  "What to do each time the program asks for input."
  (fn [game]
    (report-pause game)
    (text-field.report game)
    (var ?message (take-message game channel))
    (while ?message
      (act game ?message)
      (set ?message (channel:pop)))
    (when (or game.leaving? (and game.autosave (autosave.due? game.autosave game)))
      (machine.halt game :asked))))

(fn make-log [channel]
  "Send each notable event to the window's thread."
  (fn [...]
    (channel:push {:kind :log :text (table.concat (icollect [_ word (ipairs [...])]
                                                    (tostring word)) " ")})))

(fn start-autosave [game options]
  "Keep the game, if the app wants that; true if there is one from last time to go on with."
  (when options.autosave-path
    (set game.autosave (autosave.make-autosave options.autosave-path love.timer.getTime))
    (when (not options.resume?) (autosave.set-aside game.autosave))
    (let [resumed? (autosave.restore game.autosave game)]
      (when resumed?
        (drawing.draw-all game)
        (game.draw {:kind :show}))         ; without the pointer that the original has drawn there
      resumed?)))

(fn play [game resumed?]
  "Run the original until it ends or the player leaves, stopping only for autosaves."
  (var ending (if resumed? (machine.resume game) (machine.boot game)))
  (var over? false)
  (while (not over?)
    (when (and game.autosave (= ending.reason :asked)) (autosave.save game.autosave game))
    (when (and game.autosave (= ending.reason :exit)) (autosave.set-aside game.autosave))
    (if (and (= ending.reason :asked) (not game.leaving?)) (set ending (machine.resume game))
        (set over? true)))
  ending)

(fn run [block shown options from-window to-window turns drawings]
  "Run the original in the memory of `block` until it ends, and report how it ended. Its finished
pictures go to `shown`, in turns with the window, and the commands to draw them to `drawings`."
  (set options.block (block:getFFIPointer))
  (set options.get-seconds love.timer.getTime)
  (set options.while-alone (fn [action] (turns:performAtomic action)))
  (when options.verbose (set options.log (make-log to-window)))
  (var ?game nil)
  (set options.draw (fn [command] (note-drawing ?game command)))
  (let [game (machine.make-machine options)]
    (set ?game game)
    (set game.commands [])
    (set game.drawings drawings)
    (set game.handed-at 0)
    (set game.screen (ffi.cast "uint8_t*" (shown:getFFIPointer)))
    (set game.shown-at 0)
    (set game.polls (make-watch))
    (set game.looks (make-watch))
    (set game.on-look rest-between-looks)
    (set game.on-poll (make-poll from-window))
    (let [{: reason : message} (play game (start-autosave game options))]
      (to-window:push {:kind :ended : reason : message}))))

{: run}
