;; autosave.fnl -- Keep the game in progress, and go on with it the next time the app starts.
;;
;; An autosave is a snapshot: the original's memory and the current game's files, some of which the
;; original changes while it plays. It belongs to the player's last own save. If the folder holds
;; another one by now, the autosave is not used, or it would replace that.

(local current-game (require :host.current-game))
(local disk (require :host.disk))
(local snapshot (require :host.snapshot))

(local interval 300)                 ; seconds between autosaves
(local own-save "^gndata%d%.s16$")   ; only written when the player saves

(fn make-autosave [path get-seconds]
  "The autosave at `path`. `get-seconds` tells the time."
  {: path : get-seconds :saved-at (get-seconds)})

(fn due? [autosave game]
  "Is this a good moment to save, and is it time to?"
  (and (current-game.playing? game)
       (not game.input.interrupted)
       (= 0 (length game.input.events))
       (or game.saved? (<= interval (- (autosave.get-seconds) autosave.saved-at)))))

(fn save [autosave game]
  "Save the stopped `game` in place of the last autosave, which stays whole until this one is."
  (when (current-game.playing? game)
    (let [new-path (.. autosave.path ".new")]
      (snapshot.save game new-path (fn [name] (current-game.belongs? game name)))
      (assert (os.rename new-path autosave.path))
      (set game.saved? false)
      (set autosave.saved-at (autosave.get-seconds)))))

(fn set-aside [autosave]
  "Do not go on with this autosave the next time. It is kept beside it until the next such time."
  (os.rename autosave.path (.. autosave.path ".old")))

(fn usable? [autosave game]
  "Is there an autosave that fits this version of the app and the player's last save?"
  (when (disk.exists? autosave.path)
    (let [(ok? ?name ?saved) (pcall snapshot.find-written autosave.path own-save)]
      (and ok? ?name
           (= ?saved (disk.read-file (.. game.disk.written-folder "/" ?name)))))))

(fn restore [autosave game]
  "Make the new machine `game` go on from the autosave; false if there is none to go on from. Raises
if that fails, but only once: the next start is without it."
  (when (usable? autosave game)
    (let [(ok? message) (pcall snapshot.restore game autosave.path)]
      (when (not ok?)
        (set-aside autosave)
        (error (.. "the autosave cannot be restored; start again without it: " message) 0))
      true)))

{: make-autosave : due? : save : set-aside : restore}
