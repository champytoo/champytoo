;; name-choice-shortcuts.fnl -- Listing the names that a new player of some country could get.
;;
;; The original goes through the whole table of names up to five times, from a random place: twice
;; for the names of the country itself, then for those of countries ever less like it. The shortcut
;; makes it jump to the next name that fits. The original still takes that one, and draws whether it
;; may come again.

(local ffi (require :ffi))
(local unicorn (require :host.unicorn))
(local memory (require :host.memory))
(local layout (require :host.layout))

(local look-at-name 0x66B7A)         ; in its loop: look at one name
(local names-done 0x66E0F)           ; in its loop: is there another name to look at?
(local name-count (+ layout.slide 0xA06068))
(local owner-count (+ layout.slide 0xA3AF6A))
(local name-order (+ layout.slide 0x8C18D8))       ; which record is at each place of the table
(local names (+ layout.slide 0x8F06D8))
(local name-size 13)
(local kind-at 4)
(local owner-at 5)                   ; the country a name belongs to, as a number of a club
(local clubs (+ layout.slide 0x585260))
(local club-size 0x5BA)
(local region-at 0x1C)
(local group-at 0x1E)

;; The original's variables, from `esp`; its marks for the names it has taken are at `esp` itself.
(local looked-at 0xAFD4)
(local country-at 0xAFE0)
(local pass-at 0xAFE4)
(local wanted-kind-at 0xAFEC)

(fn read-link [guest owner offset]
  "One of the two numbers that say which countries are alike."
  (memory.read-i16 guest (+ clubs (* owner club-size) offset)))

(fn fits? [guest pass country owner]
  "Does this pass want the names of `owner`, for a player of `country`?"
  (if (< pass 3) (= owner country)
      (= owner country) false
      (let [group? (= (read-link guest owner group-at) (read-link guest country group-at))]
        (if (= pass 3) group?
            group? false
            (= (= pass 4)
               (= (read-link guest owner region-at) (read-link guest country region-at)))))))

(fn list-fitting [guest pass country]
  "For each owner of names, 1 if this pass wants its names."
  (let [count (memory.read-i16 guest owner-count)
        fitting (ffi.new "uint8_t[?]" (+ count 1))]
    (for [owner 0 (- count 1)]
      (set (. fitting owner) (if (fits? guest pass country owner) 1 0)))
    (values fitting count)))

(fn find-next [guest start left count kind taken fitting owners]
  "How many of the `left` names from place `start` on come before the next one to look at: one that
fits, or one that is wrong in a way the original has to report."
  (let [order (ffi.cast "int32_t*" (+ guest.bytes name-order))
        records (+ guest.bytes names)]
    (var skipped 0)
    (var found? false)
    (while (and (not found?) (< skipped left))
      (let [place (% (+ start skipped) count)
            number (. order place)]
        (if (or (< number 0) (<= count number)) (set found? true)
            (let [record (+ records (* number name-size))
                  owner (. (ffi.cast "int16_t*" (+ record owner-at)) 0)]
              (when (and (= (. record kind-at) kind) (= (. taken place) 0) (not= owner -1)
                         (or (< owner 0) (<= owners owner) (= (. fitting owner) 1)))
                (set found? true))))
        (when (not found?) (set skipped (+ skipped 1)))))
    (values skipped found?)))

(fn skip-others [{: cpu :memory guest}]
  "Make the current name the next one that fits, or end the pass."
  (let [stack (unicorn.get cpu :esp)
        looked (memory.read-u32 guest (+ stack looked-at))
        place (unicorn.get cpu :esi)
        count (memory.read-u32 guest name-count)
        left (- count looked)
        pass (. guest.bytes (+ stack pass-at))
        kind (+ 2 (. guest.bytes (+ stack wanted-kind-at)))
        country (memory.read-i16 guest (+ stack country-at))
        (fitting owners) (list-fitting guest pass country)
        (skipped found?) (find-next guest place left count kind (+ guest.bytes stack) fitting
                                    owners)]
    (unicorn.put cpu :esi (+ place skipped))
    (if found? (memory.write-u32 guest (+ stack looked-at) (+ looked skipped))
        (do (unicorn.put cpu :edx (+ looked skipped))
            (unicorn.put cpu :eip (+ names-done layout.slide))))))

(local shortcuts {look-at-name skip-others})

{: shortcuts}
