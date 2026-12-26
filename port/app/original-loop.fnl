;; original-loop.fnl -- The original's own thread: run it, hand it input, and let it rest when idle.

(local machine (require :host.machine))
(local input (require :host.input))
(local memory (require :host.memory))
(local layout (require :host.layout))

(local busy-gap 0.002)       ; seconds: polls closer than this mean that the program is only waiting
(local patience 20)          ; that many such polls in a row, and it may rest
(local rest-time 0.004)      ; seconds of rest, cut short by any input

(fn act [game message]
  "Do what one message from the window asks."
  (case message.kind
    :mouse (input.move-mouse game.input message.x message.y message.buttons)
    :key (input.press-key game.input message.code)))

(fn take-message [game channel]
  "The next message; an idle program waits a moment for one, so that it does not use a whole core."
  (let [now (love.timer.getTime)
        idle? (< (- now game.polled-at) busy-gap)]
    (set game.idle-polls (if idle? (+ game.idle-polls 1) 0))
    (let [?message (if (and (< patience game.idle-polls) (= 0 (length game.input.events)))
                       (channel:demand rest-time)
                       (channel:pop))]
      (set game.polled-at (love.timer.getTime))
      ?message)))

(fn make-poll [channel]
  "What to do each time the program asks for input."
  (fn [game]
    (memory.write-u32 game.memory layout.beat (+ 1 (memory.read-u32 game.memory layout.beat)))
    (var ?message (take-message game channel))
    (while ?message
      (act game ?message)
      (set ?message (channel:pop)))))

(fn make-log [channel]
  "Send each notable event to the window's thread."
  (fn [...]
    (channel:push {:kind :log :text (table.concat (icollect [_ word (ipairs [...])]
                                                    (tostring word)) " ")})))

(fn run [block options from-window to-window]
  "Run the original in the memory of `block` until it ends, and report how it ended."
  (set options.block (block:getFFIPointer))
  (set options.get-seconds love.timer.getTime)
  (when options.verbose (set options.log (make-log to-window)))
  (let [game (machine.make-machine options)]
    (set game.polled-at 0)
    (set game.idle-polls 0)
    (set game.on-poll (make-poll from-window))
    (let [{: reason : message} (machine.boot game)]
      (to-window:push {:kind :ended : reason : message}))))

{: run}
