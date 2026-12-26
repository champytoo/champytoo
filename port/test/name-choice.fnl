;; name-choice.fnl -- The shortcut to a new player's name has to list what the original lists.
;;
;;     luajit port/test/run.lua name-choice

(local compare (require :test.compare))
(local states (require :test.states))
(local machine (require :host.machine))
(local memory (require :host.memory))

(local list-names 0x66AB4)
(local list-at 0x30000)
(local count-at 0x3F000)
(local club 3)
(local first-names 1)
(local family-names 2)
;; Four with names of their own, the last of them few; two that have to take those of others.
(local countries [776 755 1788 9 1470 563])

(fn list-for [game country kind]
  "Let the original list names of a kind for a country; returns how many."
  (machine.call game list-names {:eax club :edx country :ebx kind :ecx list-at} count-at)
  (memory.read-u32 game.memory count-at))

(fn compare-lists [quick slow country kind]
  "Raise unless both machines find as many names; returns how many."
  (let [found (list-for quick country kind)
        expected (list-for slow country kind)]
    (when (not= found expected)
      (error (string.format "country %d has %d names, not %d" country found expected) 0))
    expected))

(fn run []
  "Compare a machine with the shortcut and one without."
  (let [quick (states.restore :created)
        slow (states.restore :created {:slow? true})]
    (each [_ country (ipairs countries)]
      (each [_ kind (ipairs [first-names family-names])]
        (assert (< 0 (compare-lists quick slow country kind)) "no names")
        (compare.compare-memory quick slow [])))))

{: run}
