;; fixes.fnl -- Bugs of the original that are fixed while it still runs.
;;
;; Each has a name. A machine made with that name in its `:bugs` keeps the bug, for comparing.

(local unicorn (require :host.unicorn))
(local memory (require :host.memory))
(local layout (require :host.layout))

(local name-count (+ layout.slide 0xA06068))
(local widen-size 3)             ; bytes of the instruction that `widen-name-number` replaces

(fn widen-name-number [{: cpu :memory guest}]
  "Look up a name by its whole number. The original takes the number as signed, so that names from
32768 on, which every new game has, turned into other texts or none when a save was restored. The
number for `not found` stays negative."
  (let [number (% (unicorn.get cpu :eax) 0x10000)
        known? (< number (memory.read-u32 guest name-count))]
    (unicorn.put cpu :edx (if (or known? (< number 0x8000)) number (+ number 0xFFFF0000)))
    (unicorn.put cpu :eip (+ (unicorn.get cpu :eip) widen-size))))

;; By name: the listing address where the fix steps in, and what it does there.
(local fixes {:lost-names {:address 0x1BA6B :repair widen-name-number}})

;; Bugs of pages that the port has itself, by name: they ask whether to keep them.
(local on-pages {:wrong-search-ages true :wrong-transfer-year true})

(fn install [machine bugs add-hook]
  "Fix everything but `bugs`, a table with true for each name to leave alone. `add-hook` connects a
function to a listing address."
  (each [name (pairs bugs)]
    (assert (or (. fixes name) (. on-pages name)) (.. "there is no bug called " name)))
  (each [name {: address : repair} (pairs fixes)]
    (when (not (. bugs name)) (add-hook address (fn [] (repair machine))))))

{: on-pages : install}
