;; original-loop.fnl -- The original's own thread: run it, hand it input, and let it rest when idle.

(local machine (require :host.machine))
(local input (require :host.input))
(local memory (require :host.memory))
(local layout (require :host.layout))

(local busy-gap 0.002)       ; seconds: requests closer than this mean that the program only waits
(local patience 20)          ; that many such requests in a row, and it may rest
(local rest-time 0.004)      ; seconds of rest, cut short by any input

(fn act [game message]
  "Do what one message from the window asks."
  (case message.kind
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

(fn show-life [game]
  "Let the window see that the program is not in the middle of a long computation."
  (memory.write-u32 game.memory layout.beat (+ 1 (memory.read-u32 game.memory layout.beat))))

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
    (show-life game)
    (love.timer.sleep rest-time))
  (set game.looks.last-at (love.timer.getTime)))

(fn make-poll [channel]
  "What to do each time the program asks for input."
  (fn [game]
    (show-life game)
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
    (set game.polls (make-watch))
    (set game.looks (make-watch))
    (set game.on-look rest-between-looks)
    (set game.on-poll (make-poll from-window))
    (let [{: reason : message} (machine.boot game)]
      (to-window:push {:kind :ended : reason : message}))))

{: run}
