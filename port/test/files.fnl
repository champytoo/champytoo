;; files.fnl -- What the original writes with its own library has to end up in the file.
;;
;;     luajit port/test/run.lua files

(local disk (require :host.disk))
(local driver (require :test.driver))
(local machine (require :host.machine))
(local memory (require :host.memory))
(local setup (require :test.setup))

(local open-file 0xBDAE8)         ; the C library's `fopen`, `fclose` and `fwrite`
(local close-file 0xBE7DE)
(local write-file 0xBF258)
(local name-at 0x30000)
(local mode-at 0x30100)
(local record-at 0x40000)
(local open-count 40)             ; more than the library has room for at a time
(local record-count 3)
(local record-sizes [1 511 512 4096 5000 43500])

(fn open [game name mode]
  "Open a file the way the original does."
  (memory.write-string game.memory name-at (.. name "\0"))
  (memory.write-string game.memory mode-at (.. mode "\0"))
  (let [stream (machine.call game open-file {:eax name-at :edx mode-at})]
    (assert (not= stream 0) (.. "cannot open " name))
    stream))

(fn check-records [game size]
  "Write a few records of one size and read the file back."
  (let [name (.. "test" size ".s16")
        record (string.rep "Goal! " (math.ceil (/ size 6)))
        text (record:sub 1 size)
        _ (disk.write-file (.. game.disk.written-folder "/" name)      ; an older, longer file
                           (string.rep "?" (* size (+ record-count 1))))
        stream (open game name "wb")]
    (memory.write-string game.memory record-at text)
    (for [_ 1 record-count]
      (machine.call game write-file {:eax record-at :edx size :ebx 1 :ecx stream}))
    (machine.call game close-file {:eax stream})
    (when (not= (disk.read-file (disk.find-path game.disk name)) (string.rep text record-count))
      (error (.. "records of " size " bytes got lost") 0))))

(fn check-devices [game]
  "The null device and the console are no files."
  (each [_ name (ipairs ["nul" "CON"])]
    (let [stream (open game name "wb")]
      (memory.write-string game.memory record-at "Goal!")
      (machine.call game write-file {:eax record-at :edx 5 :ebx 1 :ecx stream})
      (machine.call game close-file {:eax stream})
      (assert (not (disk.find-path game.disk name)) (.. name " became a file")))))

(fn run []
  "Open and close many files, then write records of many sizes."
  (let [game (driver.attach (setup.make-game))]
    (driver.start game)
    (for [_ 1 open-count]
      (machine.call game close-file {:eax (open game "players.db1" "rb")}))
    (each [_ size (ipairs record-sizes)] (check-records game size))
    (check-devices game)))

{: run}
