;; current-game.fnl -- What the app has to know about the game that is being played.

(local memory (require :host.memory))
(local layout (require :host.layout))

(local human-managers (+ layout.slide 0xA4495A))
(local slot (+ layout.slide 0xA44977))
(local saving-done 0x45CEC)          ; in the routine that saves: every file is written

(fn playing? [{:memory guest}]
  "Has a manager taken over a club? Before that there is nothing to lose."
  (< 0 (. guest.bytes human-managers)))

(fn belongs? [machine file-name]
  "Is this file part of the current game, and not of one in another slot?"
  (let [?number (file-name:match "^%a+(%d)%.s16$")]
    (or (not ?number) (= (tonumber ?number) (. machine.memory.bytes slot)))))

{: playing? : belongs? : saving-done}
