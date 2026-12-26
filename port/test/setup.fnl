;; setup.fnl -- A machine for a test: the user's copy of the game, and an empty folder to write to.

(local machine (require :host.machine))

(local folders [])           ; made here, so removed here

(fn make-folder []
  "A new empty folder, until `clean-up`."
  (let [folder (os.tmpname)]
    (os.remove folder)
    (assert (= 0 (os.execute (.. "mkdir " folder))))
    (table.insert folders folder)
    folder))

(fn clean-up []
  "Remove every folder that `make-folder` made."
  (while (< 0 (length folders))
    (os.execute (.. "rm -r " (table.remove folders)))))

(local game-folder (or (os.getenv "CM9798") "cm9798-official"))

(fn make-game [?options]
  "The original, ready to boot, always with the same clock. `?options` may have `:slow?`,
`:original-pages?`, `:bugs`, `:arguments`, `:draw` and `:written-folder`, to go on with the files
that another machine wrote."
  (machine.make-machine {:library (or (os.getenv "UNICORN_LIBRARY") "work/lib/libunicorn.2.dylib")
                         : game-folder
                         :written-folder (or (?. ?options :written-folder) (make-folder))
                         :slow? (?. ?options :slow?)
                         :original-pages? (?. ?options :original-pages?)
                         :bugs (?. ?options :bugs)
                         :draw (?. ?options :draw)
                         :arguments (?. ?options :arguments)}))

{: game-folder : make-game : make-folder : clean-up}
