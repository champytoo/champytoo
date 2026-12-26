;; input.fnl -- The keyboard and the mouse as the program sees them.
;;
;; The program only notices input when it asks for it. Each time it does, `machine.on-poll` may add
;; keys and mouse moves; a mouse event is then handed to the handler that the program installed.

(local unicorn (require :host.unicorn))
(local memory (require :host.memory))
(local layout (require :host.layout))
(local clock (require :host.clock))

(local zero-flag 0x40)
(local polls-between-buttons 3)     ; the program must see a press before its release
(local mouse-scale 4)               ; it asks the driver for a range of 2560 and divides by four

(fn make-input []
  "No keys waiting, the mouse in the middle."
  {:keys [] :mouse {:x 320 :y 240 :buttons 0} :events [] :polls polls-between-buttons})

(fn press-key [input code]
  "Add a key: its BIOS code, scan code above and character below."
  (table.insert input.keys code))

(fn key-waiting? [input]
  "Has a key been pressed that the program has not taken?"
  (< 0 (length input.keys)))

(fn take-character [input]
  "The next key's character, or nil. A key without one gives 0 and then its scan code."
  (let [?code (. input.keys 1)
        character (% (or ?code 0) 0x100)]
    (when ?code
      (if (= character 0)
          (set (. input.keys 1) (math.floor (/ ?code 0x100)))
          (table.remove input.keys 1))
      character)))

(fn move-mouse [input x y buttons]
  "The mouse is now at `x`, `y` with `buttons` down: 1 left, 2 right."
  (let [last (or (. input.events (length input.events)) input.mouse)
        event {: x : y : buttons}]
    (if (and (= last.buttons buttons) (< 0 (length input.events)))
        (set (. input.events (length input.events)) event)
        (table.insert input.events event))))

(fn poll [machine]
  "The program is asking for input: move the clock and let the outside world act."
  (clock.look machine.clock machine.memory)
  (set machine.input.polls (+ machine.input.polls 1))
  (when machine.on-poll (machine:on-poll)))

(fn describe-change [old new]
  "The driver's bits for what happened: moved, left down, left up, right down, right up."
  (let [went (fn [button from to]
               (and (= 0 (bit.band from.buttons button)) (not= 0 (bit.band to.buttons button))))]
    (+ 1 (if (went 1 old new) 2 0) (if (went 1 new old) 4 0)
       (if (went 2 old new) 8 0) (if (went 2 new old) 16 0))))

(fn call-handler [machine event change]
  "Run the program's mouse handler now; `finish-mouse` later puts everything back."
  (let [{: cpu : input} machine
        stack (- (unicorn.get cpu :esp) 8)]
    (set input.interrupted (collect [_ name (ipairs unicorn.general)]
                             (values name (unicorn.get cpu name))))
    (memory.write-u32 machine.memory stack layout.mouse-returned)
    (memory.write-u32 machine.memory (+ stack 4) layout.code-selector)
    (each [name value (pairs {:esp stack :eax change :ebx event.buttons :ecx (* event.x mouse-scale)
                              :edx event.y :esi 0 :edi 0 :eip input.handler.address})]
      (unicorn.put cpu name value))))

(fn deliver-mouse [machine]
  "Hand the oldest waiting mouse event to the program, unless it is still busy with one."
  (let [{: input} machine
        ?event (. input.events 1)]
    (when (and ?event (not input.interrupted)
               (or (= ?event.buttons input.mouse.buttons)
                   (<= polls-between-buttons input.polls)))
      (let [change (describe-change input.mouse ?event)]
        (when (not= ?event.buttons input.mouse.buttons) (set input.polls 0))
        (table.remove input.events 1)
        (set input.mouse ?event)
        (when (and input.handler (not= 0 (bit.band change input.handler.mask)))
          (call-handler machine ?event (bit.band change input.handler.mask)))))))

(fn finish-mouse [machine]
  "The program's mouse handler returned: go on with what it interrupted."
  (each [name value (pairs machine.input.interrupted)]
    (unicorn.put machine.cpu name value))
  (set machine.input.interrupted nil))

(fn serve-keyboard [machine]
  "Answer interrupt 16h."
  (let [{: cpu : input} machine
        service (math.floor (/ (% (unicorn.get cpu :eax) 0x10000) 0x100))]
    (if (or (= service 0x01) (= service 0x11))
        (do (poll machine)
            (unicorn.put-flag cpu zero-flag (not (key-waiting? input)))
            (when (key-waiting? input) (unicorn.put-low cpu :eax (. input.keys 1)))
            (deliver-mouse machine))
        (or (= service 0x00) (= service 0x10))
        (if (key-waiting? input)
            (unicorn.put-low cpu :eax (table.remove input.keys 1))
            (machine:fail "the program waits for a key that nobody can press"))
        (unicorn.put-low cpu :eax 0))))

(fn serve-mouse [machine]
  "Answer interrupt 33h."
  (let [{: cpu : input} machine
        service (% (unicorn.get cpu :eax) 0x10000)]
    (case service
      0 (do (unicorn.put-low cpu :eax 0xFFFF)
            (unicorn.put-low cpu :ebx 2))
      3 (do (poll machine)
            (unicorn.put-low cpu :ebx input.mouse.buttons)
            (unicorn.put-low cpu :ecx input.mouse.x)
            (unicorn.put-low cpu :edx input.mouse.y))
      4 (do (set input.mouse.x (% (unicorn.get cpu :ecx) 0x10000))
            (set input.mouse.y (% (unicorn.get cpu :edx) 0x10000)))
      0xC (set input.handler {:address (unicorn.get cpu :edx)
                              :mask (% (unicorn.get cpu :ecx) 0x10000)})
      (where (or 7 8 0xF)) nil                  ; ranges and speed: the window has its own
      _ (machine:miss (string.format "mouse service %04x" service)))))

{: make-input
 : press-key
 : key-waiting?
 : take-character
 : move-mouse
 : poll
 : deliver-mouse
 : finish-mouse
 : serve-keyboard
 : serve-mouse}
