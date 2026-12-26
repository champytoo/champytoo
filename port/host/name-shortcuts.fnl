;; name-shortcuts.fnl -- The original's table of names, without its slow loops.
;;
;; Creating a game adds tens of thousands of names to one sorted table. For each, the original moves
;; every later record along one by one, and to find the place it copies both names in capitals for
;; every comparison, measuring the text again for every letter. All this goes when Fennel owns the
;; names. The one difference in memory is the scratch space for those copies.

(local ffi (require :ffi))
(local unicorn (require :host.unicorn))
(local memory (require :host.memory))
(local layout (require :host.layout))
(local capitals (require :host.capitals))

(ffi.cdef "void *memmove(void *to, const void *from, size_t size);")

;; The table of names: records of text address, kind, link, number and count, sorted by text. And
;; for each number, its record's position.
(local records (+ layout.slide 0x8F06D8))
(local record-size 13)
(local kind-at 4)
(local link-at 5)
(local number-at 7)
(local positions (+ layout.slide 0x8C18D8))
(local count (+ layout.slide 0xA06068))
(local linked-kinds {3 true 4 true})       ; a name of these kinds belongs to one record

(local move-start 0x1BD49)       ; the loop that makes room for a record
(local move-end 0x1BD91)
(local search 0x1BA88)           ; the routine that finds a name
(local copy-capitals 0x1C0A8)    ; the routine that copies a text in capitals

;; The copies in capitals go to one of these places after the other.
(local copies (+ layout.slide 0x8BF998))
(local copy-size 400)
(local copy-count 20)
(local last-copy (+ layout.slide 0xA4497D))

(fn get-record [position]
  "Where a record is."
  (+ records (* position record-size)))

(fn number->bytes [value]
  "A number as four bytes, the lowest first."
  (let [bytes (ffi.new "uint32_t[1]" (% value 0x100000000))]
    (ffi.string bytes 4)))

;; Gives each moved record's number its new position, from `edx` down to `edi`, with `esi` at the
;; last record's number. A loop in Fennel would be too slow.
(local renumber (.. "\x8B\x06"                                  ; mov eax, [esi]
                    "\x89\x14\x85" (number->bytes positions)    ; mov [eax*4+positions], edx
                    "\x83\xEE" (string.char record-size)        ; sub esi, 13
                    "\x4A"                                      ; dec edx
                    "\x39\xFA"                                  ; cmp edx, edi
                    "\x7D\xEF"                                  ; jge to the start
                    "\xE9"                                      ; jmp move-end
                    (number->bytes (- (+ layout.slide move-end) (+ layout.helper 22)))))

(fn make-room [{: cpu :memory guest}]
  "Move every record from the new one's place on along by one, and renumber them."
  (let [last (unicorn.get cpu :edx)
        first (unicorn.get cpu :ecx)
        from (get-record (- first 1))]
    (ffi.C.memmove (+ guest.bytes from record-size) (+ guest.bytes from)
                   (* record-size (- (+ last 1) first)))
    (memory.write-string guest layout.helper renumber)
    (unicorn.put cpu :esi (+ (get-record last) number-at))
    (unicorn.put cpu :edi first)
    (unicorn.put cpu :eip layout.helper)))

(fn make-compare [guest text whole?]
  "A function that compares `text` with the record at a position: negative, 0 or positive. Without
`whole?` only as many letters count as `text` has."
  (let [wanted (capitals.read-capitals guest text)
        size (length wanted)]
    (fn [position]
      (let [found (capitals.read-capitals guest (memory.read-u32 guest (get-record position)))
            compared (if whole? found (found:sub 1 size))]
        (if (= wanted compared) 0 (< wanted compared) -1 1)))))

(fn find-place [compare last]
  "The position the original's search ends at, among records 0 to `last`."
  (if (= 0 (compare 0)) 0
      (= 0 (compare last)) last
      (do (var from 0)
          (var to last)
          (var previous -1)
          (var middle (math.floor (/ last 2)))
          (while (not= middle previous)
            (let [order (compare middle)]
              (when (<= 0 order) (set from middle))
              (when (<= order 0) (set to middle))
              (set previous middle)
              (set middle (+ from (math.floor (/ (- to from) 2))))))
          middle)))

(fn fits? [guest position kind link]
  "Is the record at `position` of this kind, and does it belong to the same club or person?"
  (let [record (get-record position)]
    (and (= kind (. guest.bytes (+ record kind-at)))
         (or (not (. linked-kinds kind)) (< link 0)
             (= link (memory.read-i16 guest (+ record link-at)))))))

(fn find-among-equals [guest compare place last kind link]
  "The first record with the same text as the one at `place` that also fits, or nil."
  (var first place)
  (while (and (< 0 first) (= 0 (compare (- first 1)))) (set first (- first 1)))
  (var final place)
  (while (and (< final last) (= 0 (compare (+ final 1)))) (set final (+ final 1)))
  (var ?found nil)
  (while (and (not ?found) (<= first final))
    (when (fits? guest first kind link) (set ?found first))
    (set first (+ first 1)))
  ?found)

(fn find-name [{: cpu :memory guest}]
  "Do all of the search and return from it: `al` is 0 when found, -1 or 1 when the name would go
before or after the place, which goes where the caller asked for it."
  (let [stack (unicorn.get cpu :esp)
        kind (% (unicorn.get cpu :edx) 0x100)
        link (bit.arshift (bit.lshift (unicorn.get cpu :ebx) 16) 16)
        whole? (not= 0 (% (unicorn.get cpu :ecx) 0x100))
        compare (make-compare guest (unicorn.get cpu :eax) whole?)
        last (- (memory.read-u32 guest count) 1)
        place (find-place compare last)
        order (compare place)
        ?found (when (= order 0) (find-among-equals guest compare place last kind link))]
    (memory.write-u32 guest (memory.read-u32 guest (+ stack 4)) (or ?found place))
    (unicorn.put cpu :eax (if ?found 0 (< order 0) 0xFF 1))
    (unicorn.put cpu :esp (+ stack 8))
    (unicorn.put cpu :eip (memory.read-u32 guest stack))))

(fn copy-text [{: cpu :memory guest}]
  "Do all of the copying in capitals and return from it, with the copy's address in `eax`."
  (let [stack (unicorn.get cpu :esp)
        copy (% (+ (. guest.bytes last-copy) 1) copy-count)
        address (+ copies (* copy copy-size))]
    (memory.write-string guest address
                         (.. (capitals.read-capitals guest (unicorn.get cpu :eax)) "\0"))
    (set (. guest.bytes last-copy) copy)
    (unicorn.put cpu :eax address)
    (unicorn.put cpu :esp (+ stack 4))
    (unicorn.put cpu :eip (memory.read-u32 guest stack))))

(local shortcuts {copy-capitals copy-text move-start make-room search find-name})

{: shortcuts}
