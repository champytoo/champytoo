;; pages.fnl -- Let the original's own page and the port's go the same way, and compare them.
;;
;; A pair is two machines in the same state: the first shows the original's pages. After each step
;; the pages, the controls and the state of the random numbers have to be equal, and in the end all
;; memory.

(local ffi (require :ffi))
(local compare (require :test.compare))
(local driver (require :test.driver))
(local fixes (require :host.fixes))
(local layout (require :host.layout))
(local machine (require :host.machine))
(local memory (require :host.memory))
(local states (require :test.states))
(local video (require :host.video))

(local page (+ layout.slide 0xA47702))
(local controls-table (+ layout.slide 0xA0606C))
(local control-count 150)
(local control-size 22)
(local width-at 4)
(local random-state 0xF6ED8)
(local random-size 4)

;; What differs because the port does not use it: the original's notes on its last box and grid, the
;; text for the printer, the ring of texts being put together, what its C library remembers of the
;; last file that it closed, the host's places for texts, and the choices of the search for players
;; with its list of who was found. The controls come first; they were compared on each page.
(local scratch [[0xA0606C 0xCE4] [0xA3AF7C 0x26] [0xA06D50 0x194] [0x8BCEA0 10000]
                [0x8BF998 0x1F40] [0xA4497D 1] [0xF6CCE 26]
                [(- layout.text layout.slide) 0x100] [(- layout.message layout.slide) 0x600]
                [0x97F4B0 0x1E0] [0x19E7A8 0x182B8]])

(fn same-bytes? [one other start size]
  "Do the two machines agree on a stretch of memory?"
  (= 0 (ffi.C.memcmp (+ one.memory.bytes start) (+ other.memory.bytes start) size)))

(fn find-pixel [one other]
  "The first place where the pages differ."
  (faccumulate [?found nil i 0 (- video.picture-size 1) &until ?found]
    (when (not= (. one.memory.bytes (+ page i)) (. other.memory.bytes (+ page i)))
      (string.format "%d,%d" (% i video.width) (math.floor (/ i video.width))))))

(fn same-control? [one other number]
  "Have both the same control with this number? One without a width cannot be clicked."
  (let [at (+ controls-table (* number control-size))
        empty? (fn [game] (= 0 (memory.read-u16 game.memory (+ at width-at))))]
    (or (same-bytes? one other at control-size) (and (empty? one) (empty? other)))))

(fn compare-pages [[one other] where]
  "Raise unless both show the same page with the same controls."
  (when (not (same-bytes? one other page video.picture-size))
    (error (.. where ": the page differs at " (find-pixel one other)) 0))
  (for [number 0 (- control-count 1)]
    (when (not (same-control? one other number))
      (error (.. where ": another control " number) 0))))

(fn compare-shown [[one other &as pair] where]
  "Raise unless they are the same in everything that can be compared while a page is shown."
  (compare-pages pair where)
  (when (not (same-bytes? one other (+ layout.slide random-state) random-size))
    (error (.. where ": other random draws") 0)))

(fn make-pair [state ?prepare]
  "The original and the port in the same state, which `?prepare` may change. The port keeps the
bugs of its pages."
  (let [pair [(states.restore state {:original-pages? true})
              (states.restore state {:bugs fixes.on-pages})]]
    (each [_ game (ipairs pair)] (when ?prepare (?prepare game.memory.bytes)))
    pair))

(fn begin [pair listing registers]
  "Call the routine of a page in both, up to where it waits or returns. Returns both endings."
  (icollect [_ game (ipairs pair)]
    (do (set game.answer nil)
        (machine.start game (fn []
                              (set game.answer (machine.call game listing
                                                             (collect [k v (pairs registers)]
                                                               (values k v)))))))))

(fn act [pair action]
  "Do the same in both. Returns both endings."
  (icollect [_ game (ipairs pair)]
    (let [(ok? message) (pcall action game)]
      (if ok? {:reason :asked}
          game.answer {:reason :returned}
          {:reason :failed : message}))))

(fn compare-endings [[one other &as pair] endings where]
  "Raise unless both have returned, or both wait on the same page; true if they have returned."
  (each [i {: reason : message} (ipairs endings)]
    (assert (or (= reason :asked) (= reason :returned))
            (.. where (if (= i 1) ", the original: " ", the port: ") (or message ""))))
  (assert (= (. endings 1 :reason) (. endings 2 :reason)) (.. where ": only one has returned"))
  (let [returned? (= :returned (. endings 1 :reason))]
    (when (not returned?) (compare-shown pair where))
    returned?))

(fn press [pair number where]
  "Click a control in both and compare; true if the page is left."
  (compare-endings pair (act pair (fn [game] (driver.press game number))) where))

(fn close [pair]
  "Give back the memory of both, which is much."
  (each [_ game (ipairs pair)] (machine.close game))
  (collectgarbage))

(fn compare-everything [[one other &as pair]]
  "Compare all memory. The machines are of no use after it, and closed."
  (let [ignored (icollect [_ region (ipairs scratch)] region)]
    (table.insert ignored (compare.find-stack one))
    (compare.compare-memory one other ignored)
    (close pair)))

{: same-bytes?
 : compare-pages
 : make-pair
 : begin
 : act
 : compare-endings
 : press
 : close
 : compare-everything}
