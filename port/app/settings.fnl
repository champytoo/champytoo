;; settings.fnl -- How the app is set up: LÖVE's configuration, the command line and the folders.

(local disk (require :host.disk))

(local identity-name "championship-manager-9798")
(local title "Championship Manager 97/98")
(local written-name "original")     ; in LÖVE's save folder: what the original writes
(local autosave-name "autosave")
(local library-name "libunicorn.2.dylib")

(fn has-argument? [name]
  "Was the app started with this word?"
  (accumulate [found? false _ value (ipairs (or _G.arg []))] (or found? (= value name))))

(fn list-kept-bugs []
  "The bugs of the original that `--keep-bug=NAME` asks for; the names are in `host/fixes.fnl`."
  (collect [_ value (ipairs (or _G.arg []))]
    (case (value:match "^%-%-keep%-bug=(.+)$")
      name (values name true))))

(fn configure []
  "Tell LÖVE about the window. `--check` runs without one."
  (fn love.conf [config]
    "LÖVE calls this before it opens the window."
    (set config.identity identity-name)
    (set config.version "12.0")
    (set config.highdpi true)
    (set config.window.title title)
    (set config.window.width 960)
    (set config.window.height 720)
    (set config.window.minwidth 320)
    (set config.window.minheight 240)
    (set config.window.resizable true)
    (set config.modules.physics false)
    (set config.modules.video false)
    (when (has-argument? "--check")
      (set config.modules.window false)
      (set config.modules.graphics false)
      (set config.modules.mouse false)
      (set config.modules.audio false))))

(fn exists? [path]
  "Is there a readable file at `path`?"
  (let [file (io.open path :rb)]
    (when file (file:close))
    (not= nil file)))

(fn choose [paths test]
  "The first of `paths` for which `test` finds a file, or nil."
  (accumulate [found nil _ path (ipairs paths)]
    (or found (when (exists? (test path)) path))))

(fn find-game []
  "The folder with the player's copy of the game, or nil."
  (choose [(or (os.getenv "CM9798") "")
           (.. (love.filesystem.getSource) "/../cm9798-official")
           (.. (love.filesystem.getSaveDirectory) "/cm9798")]
          (fn [folder] (.. folder "/CM2E16.EXE"))))

(fn find-library []
  "The Unicorn library, or nil. `tools/setup.sh` puts it in place."
  (choose [(or (os.getenv "UNICORN_LIBRARY") "")
           (.. (love.filesystem.getSource) "/../work/lib/" library-name)]
          (fn [path] path)))

(fn find-problem [game-folder library]
  "What the player has to do before the game can start, or nil."
  (if (not game-folder)
      (.. "The game's files were not found.\n\nPut your copy of Championship Manager 97/98,\n"
          "with the official patch (v2.93), in\n"
          (love.filesystem.getSaveDirectory) "/cm9798")
      (not library) "The Unicorn library was not found.\n\nRun  sh tools/setup.sh  once."))

(fn get-local-time []
  "Now, in seconds since 1970 as the player's own clock shows it."
  (let [now (os.time)
        universal (os.date "!*t" now)]
    (set universal.isdst (. (os.date "*t" now) :isdst))
    (+ now (os.difftime now (os.time universal)))))

(fn read-game-font [number]
  "The data of one of the game's own fonts."
  (let [game-disk (disk.make-disk (find-game) "")]
    (disk.read-file (disk.find-path game-disk (.. "my" number ".fnt")))))

(fn get-options []
  "What the original needs to run, and `:problem` if something is missing."
  (let [game-folder (find-game)
        library (find-library)
        written-folder (if (has-argument? "--check") :check written-name)]
    (love.filesystem.createDirectory written-folder)
    {: game-folder
     : library
     :written-folder (.. (love.filesystem.getSaveDirectory) "/" written-folder)
     :autosave-path (when (not (has-argument? "--check"))
                      (.. (love.filesystem.getSaveDirectory) "/" autosave-name))
     :resume? (not (has-argument? "--no-resume"))
     :start (get-local-time)
     :verbose (has-argument? "--verbose")
     :bugs (list-kept-bugs)
     :problem (find-problem game-folder library)}))

{: configure : has-argument? : get-options : read-game-font}
