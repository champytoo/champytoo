;; history.fnl -- The shortcut that finds players of past seasons has to leave what a search leaves.
;;
;;     luajit port/test/run.lua history

(local compare (require :test.compare))
(local states (require :test.states))
(local disk (require :host.disk))
(local machine (require :host.machine))

(local load-history 0x3C10C)
(local file-name "plhist98.bin")
(local people 250)                ; of the file's 19,596: the original takes a while for each
(local save-slot 1)
(local scratch [[0x8BF998 (* 20 400)] [0xA4497D 1]])     ; names in capitals, and which copy is next

(fn load-some-history [game]
  "Read the first people in the file into a new game."
  (let [data (disk.read-file (disk.find-path game.disk file-name))
        count (string.char (bit.band people 255) (bit.rshift people 8))]
    (disk.write-file (.. game.disk.written-folder "/" file-name) (.. count (data:sub 3)))
    (machine.call game load-history {:eax save-slot})
    (disk.read-file (disk.find-path game.disk "plhist1.s16"))))

(fn run []
  "Compare a machine with the shortcut and one without."
  (let [quick (states.restore :created)
        slow (states.restore :created {:slow? true})
        quick-file (load-some-history quick)
        slow-file (load-some-history slow)]
    (when (not= quick-file slow-file) (error "the files of past seasons differ" 0))
    (compare.compare-memory quick slow scratch)))

{: run}
