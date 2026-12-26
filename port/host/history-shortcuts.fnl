;; history-shortcuts.fnl -- Finding the players that the file of past seasons names, by name.
;;
;; For each of the file's 19,596 people the original goes through all players of the game, up to
;; twice, and compares names last. The shortcut lets it look only at those with the same name; it
;; still decides itself which of them is meant.

(local unicorn (require :host.unicorn))
(local memory (require :host.memory))
(local layout (require :host.layout))
(local capitals (require :host.capitals))

(local load-history 0x3C10C)         ; the routine that reads the file
(local next-player 0x3C4F6)          ; in its search: is there another player to look at?
(local current-player-at 0x14C)      ; from `esp`; the wanted name is at `esp` itself
(local player-count (+ layout.slide 0xA3AF32))
(local players (+ layout.slide 0x1F3DE0))
(local player-size 360)
(local family-name-at 4)             ; the first name comes at the start

(fn read-player-name [guest number]
  "A player's whole name in capitals, the way the original puts it together: `SHEARER,ALAN`."
  (let [player (+ players (* number player-size))
        first-name (capitals.read-capitals guest (memory.read-u32 guest player))
        family-name (capitals.read-capitals guest
                                            (memory.read-u32 guest (+ player family-name-at)))]
    (.. family-name (if (= first-name "") "" ",") first-name)))

(fn index-players [guest]
  "The numbers of the players of each name, in order."
  (let [numbers {}]
    (for [number 0 (- (memory.read-i16 guest player-count) 1)]
      (let [name (read-player-name guest number)]
        (when (not (. numbers name)) (set (. numbers name) []))
        (table.insert (. numbers name) number)))
    numbers))

(var index {})          ; `:guest`, and the `:numbers` of its players by name

(fn forget-index []
  "The players may have changed since the last time."
  (set index {}))

(fn skip-others [{: cpu :memory guest}]
  "Make the current player the next one with the wanted name, or go past the last player."
  (when (not= index.guest guest)
    (set index {: guest :numbers (index-players guest)}))
  (let [stack (unicorn.get cpu :esp)
        at (+ stack current-player-at)
        current (memory.read-i16 guest at)
        same-name (or (. index.numbers (capitals.read-capitals guest stack)) [])
        ?next (accumulate [found nil _ number (ipairs same-name)]
                (or found (when (<= current number) number)))]
    (memory.write-u16 guest at (or ?next (memory.read-i16 guest player-count)))))

(local shortcuts {load-history forget-index next-player skip-others})

{: shortcuts}
