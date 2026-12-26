;; sort-shortcuts.fnl -- The original's sorting of all players, without its slow loop.
;;
;; To choose whom to load, the original sorts some 19,000 players by ability and later back into the
;; order of the file. In each pass it compares one record with every later one and swaps the two
;; whenever they are the wrong way round. The order this gives to equals decides who is in the game,
;; so the shortcut makes the same swaps, and only finds the next one faster.

(local ffi (require :ffi))
(local unicorn (require :host.unicorn))
(local memory (require :host.memory))
(local layout (require :host.layout))

(local record-size 10)
(local ability-at 5)
(local file-order-at 6)
(local count-at 0x16E8)              ; from `esp`
(local lowest-key -0x80000000)

(fn make-maxima [count read-key]
  "A tree over keys 0 to `count` - 1, each node the highest key below it: node 1 is the top, and
key `i` is node `size` + `i`."
  (var size 1)
  (while (< size count) (set size (* size 2)))
  (let [nodes (ffi.new "int32_t[?]" (* size 2))]
    (for [i 0 (- size 1)]
      (set (. nodes (+ size i)) (if (< i count) (read-key i) lowest-key)))
    (for [node (- size 1) 1 -1]
      (set (. nodes node) (math.max (. nodes (* node 2)) (. nodes (+ (* node 2) 1)))))
    {: nodes : size}))

(fn set-key [{: nodes : size} i key]
  "Change one key."
  (var node (+ size i))
  (set (. nodes node) key)
  (while (< 1 node)
    (set node (math.floor (/ node 2)))
    (set (. nodes node) (math.max (. nodes (* node 2)) (. nodes (+ (* node 2) 1))))))

(fn find-higher [{: nodes : size} i key]
  "The first place after `i` whose key is higher than `key`, or nil."
  (var node (+ size i))
  (var ?found nil)
  ;; Up, until there is a higher key to the right; then down to the first of them.
  (while (and (not ?found) (< 1 node))
    (if (and (= 0 (% node 2)) (< key (. nodes (+ node 1))))
        (set ?found (+ node 1))
        (set node (math.floor (/ node 2)))))
  (when ?found
    (var place ?found)
    (while (< place size)
      (set place (* place 2))
      (when (<= (. nodes place) key) (set place (+ place 1))))
    (- place size)))

(local held (ffi.new "uint8_t[?]" record-size))

(fn swap-records [one other]
  "Exchange the records at two pointers."
  (ffi.copy held one record-size)
  (ffi.copy one other record-size)
  (ffi.copy other held record-size))

(fn do-pass [maxima records first]
  "Put the highest record from `first` on in place `first`, with every swap the original makes."
  (let [{: nodes : size} maxima
        record (+ records (* first record-size))]
    (var key (. nodes (+ size first)))
    (var ?next (find-higher maxima first key))
    (while ?next
      (let [higher (. nodes (+ size ?next))]
        (swap-records record (+ records (* ?next record-size)))
        (set-key maxima ?next key)
        (set key higher)
        (set ?next (find-higher maxima ?next key))))))

(fn end-pass [cpu count loop-end]
  "Go on after the original's loop, with what it leaves in the processor."
  (unicorn.put cpu :ecx count)
  (unicorn.put cpu :edx count)
  (unicorn.put cpu :edi (- count 1))
  (unicorn.put cpu :eip (+ loop-end layout.slide)))

(fn read-pass [{: cpu :memory guest}]
  "What the pass that starts now works on."
  {: guest
   :first (unicorn.get cpu :esi)
   :address (unicorn.get cpu :ebp)
   :count (memory.read-i16 guest (+ (unicorn.get cpu :esp) count-at))})

(fn follows? [pass ?last]
  "Is this the pass after `?last`? If not, it is a new sort, or one that a snapshot was in."
  (and ?last (= pass.guest ?last.guest) (= pass.address ?last.address) (= pass.count ?last.count)
       (= pass.first (+ ?last.first 1))))

(var ?last-by-ability nil)

(fn sort-by-ability [machine]
  "Do one pass of the first sort."
  (let [pass (read-pass machine)
        {: guest : first : address : count} pass]
    (set pass.maxima
         (if (follows? pass ?last-by-ability) ?last-by-ability.maxima
             (make-maxima count (fn [i]
                                  (. guest.bytes (+ address (* i record-size) ability-at))))))
    (do-pass pass.maxima (+ guest.bytes address) first)
    (set ?last-by-ability pass)
    (end-pass machine.cpu count 0x39EE3)))

(fn put-in-file-order [{: guest : address : count}]
  "Sort all records at once: no two have the same place in the file, so there is only one order."
  (let [records (+ guest.bytes address)
        old (ffi.new "uint8_t[?]" (* count record-size))
        places (fcollect [i 0 (- count 1)] i)
        key (fn [i] (memory.read-i16 guest (+ address (* i record-size) file-order-at)))
        keys (collect [_ i (ipairs places)] (values i (key i)))]
    (ffi.copy old records (* count record-size))
    (table.sort places (fn [one other] (< (. keys one) (. keys other))))
    (each [i place (ipairs places)]
      (ffi.copy (+ records (* (- i 1) record-size)) (+ old (* place record-size)) record-size))))

(var ?last-by-file-order nil)

(fn sort-by-file-order [machine]
  "Do the whole second sort in its first pass, and nothing in the others."
  (let [pass (read-pass machine)]
    (when (not (follows? pass ?last-by-file-order)) (put-in-file-order pass))
    (set ?last-by-file-order pass)
    (end-pass machine.cpu pass.count 0x3A364)))

(local shortcuts {0x39EAA sort-by-ability 0x3A329 sort-by-file-order})

{: shortcuts}
