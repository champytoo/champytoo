;; names.fnl -- The shortcuts in the table of names have to leave what the original's loops leave.
;;
;;     luajit port/test/run.lua names
;;
;; Two machines add and look up the same names, one with the shortcuts, one without, and then all of
;; their memory is compared.

(local compare (require :test.compare))
(local driver (require :test.driver))
(local setup (require :test.setup))
(local layout (require :host.layout))
(local machine (require :host.machine))
(local memory (require :host.memory))

(local add-name 0x1B704)
(local find-name 0x1B888)
(local owner-count 0xA3AF6A)          ; how many records a name of kind 3 or 4 may belong to
(local copy-capitals 0x1C0A8)
(local text-at 0x30000)
(local scratch [[0x8BF998 (* 20 400)] [0xA4497D 1]])     ; names in capitals, and which copy is next
(local letters "abcXYZ' -\xE9\xC9\xFE\xDF")
(local name-count 1500)

(fn make-names []
  "Names of a few letters, so that many are equal, or equal but for capitals; some end in `*`."
  (math.randomseed 1)
  (fcollect [_ 1 name-count]
    (let [size (math.random 1 4)
          kind (math.random 0 5)
          pick (fn [] (let [at (math.random (length letters))] (letters:sub at at)))
          text (faccumulate [text "" _ 1 size] (.. text (pick)))]
      {:text (if (= 1 (math.random 20)) (.. text "*") text)
       : kind
       :link (if (or (= kind 3) (= kind 4)) (math.random -1 3) (math.random -1 9))})))

(fn call-with-name [game routine {: text : kind : link}]
  "Call one of the original's routines for a name."
  (memory.write-string game.memory text-at (.. text "\0"))
  (machine.call game routine {:eax text-at :edx kind :ebx link}))

(fn use-names [game names]
  "Add every name, look up every name and some others, and return what the routines answered."
  (let [answers []]
    (each [_ name (ipairs names)] (table.insert answers (call-with-name game add-name name)))
    (each [_ {: text : kind : link} (ipairs names)]
      (each [_ wanted (ipairs [text (text:sub 1 1) (text:upper) (.. text "q")])]
        (table.insert answers (call-with-name game find-name {:text wanted : kind : link}))))
    answers))

(fn read-copy [game text]
  "What the routine that copies in capitals makes of `text`."
  (memory.read-text game.memory (call-with-name game copy-capitals {: text :kind 0 :link 0})))

(fn compare-copies [one other]
  "Raise at the first letter, alone or in a word, that is not the same in capitals."
  (for [code 1 255]
    (each [_ text (ipairs [(string.char code) (.. "a" (string.char code) "z")])]
      (when (not= (read-copy one text) (read-copy other text))
        (error (string.format "the copy of letter %x differs" code) 0)))))

(fn run []
  "Compare the two machines."
  (let [names (make-names)
        quick (driver.attach (setup.make-game))
        slow (driver.attach (setup.make-game {:slow? true}))
        _ (each [_ game (ipairs [quick slow])]
            (driver.start game)
            (memory.write-u16 game.memory (+ owner-count layout.slide) 10))
        quick-answers (use-names quick names)
        slow-answers (use-names slow names)]
    (each [i answer (ipairs slow-answers)]
      (when (not= answer (. quick-answers i))
        (error (string.format "answer %d is %d, not %d" i (. quick-answers i) answer) 0)))
    (compare.compare-memory quick slow scratch)
    (compare-copies quick slow)))

{: run}
