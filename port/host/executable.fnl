;; executable.fnl -- Load a DOS/4GW program (an LE file) into guest memory and relocate it.

(local ffi (require :ffi))

(fn make-reader [data]
  "Functions that read little-endian numbers from the string `data` at an offset."
  (let [bytes (ffi.cast "const uint8_t*" data)]
    {: data
     :u8 (fn [at] (. bytes at))
     :u16 (fn [at] (. (ffi.cast "const uint16_t*" (+ bytes at)) 0))
     :i16 (fn [at] (. (ffi.cast "const int16_t*" (+ bytes at)) 0))
     :u32 (fn [at] (. (ffi.cast "const uint32_t*" (+ bytes at)) 0))
     :pointer (fn [at] (+ bytes at))}))

(fn find-header [reader]
  "Where the program's DOS stub starts and where its LE header is."
  (var stub (reader.data:find "MZ" 1 true))
  (var ?header nil)
  (while (and stub (not ?header))
    (let [start (- stub 1)
          header (when (<= (+ start 0x40) (length reader.data))
                   (+ start (reader.u32 (+ start 0x3C))))]
      (if (and header (= (reader.data:sub (+ header 1) (+ header 4)) "LE\0\0"))
          (set ?header header)
          (set stub (reader.data:find "MZ" (+ stub 1) true)))))
  (assert ?header "this is not a DOS/4GW program")
  (values (- stub 1) ?header))

(fn read-objects [reader header slide]
  "The program's segments: base address, size, first page and page count."
  (let [start (+ header (reader.u32 (+ header 0x40)))]
    (fcollect [i 0 (- (reader.u32 (+ header 0x44)) 1)]
      (let [at (+ start (* 24 i))]
        {:size (reader.u32 at)
         :base (+ slide (reader.u32 (+ at 4)))
         :page (- (reader.u32 (+ at 12)) 1)
         :pages (reader.u32 (+ at 16))}))))

(fn read-relocation [reader at]
  "One relocation record: what it asks for, and where the next record starts."
  (let [source (reader.u8 at)
        flags (reader.u8 (+ at 1))
        wide-object? (not= 0 (bit.band flags 0x40))
        wide-target? (not= 0 (bit.band flags 0x10))
        object-at (+ at 4)
        target-at (+ object-at (if wide-object? 2 1))
        kind (bit.band source 0xF)
        selector? (= kind 2)]
    (assert (and (= 0 (bit.band source 0x20)) (= 0 (bit.band flags 3))) "unknown relocation")
    (values {: kind
             :offset (reader.i16 (+ at 2))
             :object (if wide-object? (reader.u16 object-at) (reader.u8 object-at))
             :target (if selector? 0 wide-target? (reader.u32 target-at) (reader.u16 target-at))}
            (+ target-at (if selector? 0 wide-target? 4 2)))))

(fn relocate-page [reader memory objects address first-record last-record]
  "Apply the records between two places in the file to the page at `address`."
  (var at first-record)
  (while (< at last-record)
    (let [(record next-record) (read-relocation reader at)
          object (. objects record.object)
          site (+ address record.offset)
          place (ffi.cast "uint32_t*" (+ memory.bytes site))]
      (when object                              ; a record can name no object
        (let [value (+ object.base record.target)]
          (case record.kind
            7 (set (. place 0) value)
            8 (set (. place 0) (% (- value site 4) 0x100000000)))))
      (set at next-record))))

(fn load [data memory slide]
  "Copy the program in the string `data` into `memory`, `slide` above where it is linked."
  (let [reader (make-reader data)
        (stub header) (find-header reader)
        field (fn [offset] (reader.u32 (+ header offset)))
        objects (read-objects reader header slide)
        (page-size page-count) (values (field 0x28) (field 0x14))
        pages-at (+ stub (field 0x80))
        page-table (+ header (field 0x68))
        records (+ header (field 0x6C))]
    (each [_ {: base : page : pages} (ipairs objects)]
      (for [i 0 (- pages 1)]
        (let [number (+ page i)
              size (if (= number (- page-count 1)) (field 0x2C) page-size)]
          (ffi.copy (+ memory.bytes base (* i page-size))
                    (reader.pointer (+ pages-at (* number page-size))) size))))
    (each [_ {: base : page : pages} (ipairs objects)]
      (for [i 0 (- pages 1)]
        (let [entry (+ page-table (* 4 (+ page i)))]
          (relocate-page reader memory objects (+ base (* i page-size))
                         (+ records (reader.u32 entry)) (+ records (reader.u32 (+ entry 4)))))))
    (let [code (. objects (field 0x18))
          stack (. objects (field 0x20))
          top (accumulate [top 0 _ {: base : size} (ipairs objects)] (math.max top (+ base size)))]
      {:base (. objects 1 :base) : top :code-end (+ code.base code.size)
       :entry (+ code.base (field 0x1C)) :stack (+ stack.base (field 0x24))})))

{: load}
