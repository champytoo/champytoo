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

(fn make-shortcut [read-key loop-end]
  "A shortcut for one of the two sorts: `read-key` gives a record's key, the highest to go first."
  (var state {})
  (fn [{: cpu :memory guest}]
    (let [first (unicorn.get cpu :esi)
          address (unicorn.get cpu :ebp)
          count (memory.read-i16 guest (+ (unicorn.get cpu :esp) count-at))
          records (+ guest.bytes address)]
      ;; Passes come in order; anything else is a new sort, or one that a snapshot was in.
      (when (not (and (= state.guest guest) (= state.next first)
                      (= state.address address) (= state.count count)))
        (set state {: guest : address : count
                    :maxima (make-maxima count (fn [i]
                                                 (read-key guest (+ address (* i record-size)))))}))
      (do-pass state.maxima records first)
      (set state.next (+ first 1))
      (unicorn.put cpu :ecx count)
      (unicorn.put cpu :edx count)
      (unicorn.put cpu :edi (- count 1))
      (unicorn.put cpu :eip (+ loop-end layout.slide)))))

(local by-ability (make-shortcut (fn [guest record] (. guest.bytes (+ record ability-at)))
                                 0x39EE3))
(local by-file-order (make-shortcut (fn [guest record]
                                      (- (memory.read-i16 guest (+ record file-order-at))))
                                    0x3A364))

(local shortcuts {0x39EAA by-ability 0x3A329 by-file-order})

{: shortcuts}
