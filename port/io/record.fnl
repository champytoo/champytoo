;; record.fnl -- Turn records of fixed size into plain tables with named fields, and back.
;;
;; A layout is a list of fields `[name kind offset ?extra]`. The kinds:
;;
;;     :u8 :i8 :i16 :i32 :f64     a number
;;     :flag                  a byte that is 0 or 1, as false or true
;;     :link                  the place of another record in its list, or nil for none
;;     :short-link            the same in one byte
;;     :nation                a link to the country, or for a country its continent, as a keyword
;;     :links                 several links; `?extra` has their `:count`, and the `:step` in bytes
;;                            from each to the next. A table by number, without those that are none
;;     :numbers               several numbers in the same way; `?extra` has their `:kind` too
;;     :choice                a byte that means one of the keywords in `?extra`, from 0
;;     :date                  three bytes, as `{:day :month :year}`; the year counts from 1900
;;     :pair                  two bits of a byte; `?extra` is the number of the lower one
;;
;; Bytes that no field names stay in `bytes`, so that writing a record loses nothing. A field is
;; read when it is first asked for, because most of them never are; so `pairs` does not find them
;; all.

(local ffi (require :ffi))

(local no-short-link 255)
(local first-continent 1100)
(local continents [:africa :asia :north-america :europe :oceania :south-america :defunct])

(local pointer-types {:u8 "uint8_t*" :i8 "int8_t*" :i16 "int16_t*" :i32 "int32_t*" :f64 "double*"
                      :link "int16_t*"})

(fn read-number [bytes kind offset]
  "The number of this kind at `offset`."
  (tonumber (. (ffi.cast (. pointer-types kind) (+ bytes offset)) 0)))

(fn write-number [bytes kind offset value]
  "Store a number of this kind."
  (let [place (ffi.cast (. pointer-types kind) (+ bytes offset))]
    (set (. place 0) value)))

(fn read-link [bytes offset]
  "The place of the record that the number at `offset` means, or nil. The original counts from 0."
  (let [number (read-number bytes :link offset)]
    (when (not= number -1) (+ number 1))))

(fn read-links [bytes offset {: count : step}]
  "Several links, by their number from 1."
  (let [links {}]
    (for [i 1 count] (set (. links i) (read-link bytes (+ offset (* step (- i 1))))))
    links))

(fn read-numbers [bytes offset {: count : step : kind}]
  "Several numbers, by their place from 1."
  (fcollect [i 1 count] (read-number bytes kind (+ offset (* step (- i 1))))))

(fn find-choice [choices value]
  "The number of a keyword, from 0. A number that has none stays as it is."
  (or (faccumulate [?found nil i 1 (length choices)]
        (if (= value (. choices i)) (- i 1) ?found))
      value))

(fn read-nation [bytes offset]
  "The place of a country's record, or a continent."
  (or (. continents (+ 1 (- (read-number bytes :link offset) first-continent)))
      (read-link bytes offset)))

(fn get-nation-number [value]
  "How the original stores a country or continent."
  (or (faccumulate [?found nil i 1 (length continents)]
        (if (= value (. continents i)) (+ first-continent i -1) ?found))
      (- (or value 0) 1)))

(fn read-field [bytes kind offset ?extra]
  "The value of one field."
  (case kind
    :flag (not= 0 (. bytes offset))
    :link (read-link bytes offset)
    :links (read-links bytes offset ?extra)
    :numbers (read-numbers bytes offset ?extra)
    :choice (or (. ?extra (+ 1 (. bytes offset))) (. bytes offset))
    :short-link (when (not= no-short-link (. bytes offset)) (+ 1 (. bytes offset)))
    :nation (read-nation bytes offset)
    :date {:day (. bytes offset) :month (. bytes (+ offset 1)) :year (. bytes (+ offset 2))}
    :pair (bit.band 3 (bit.rshift (. bytes offset) ?extra))
    _ (read-number bytes kind offset)))

(fn write-field [bytes value kind offset ?extra]
  "Store the value of one field, if it is another one than the bytes hold already."
  (case kind
    :flag (when (not= value (not= 0 (. bytes offset)))
            (set (. bytes offset) (if value 1 0)))
    :link (write-number bytes kind offset (if value (- value 1) -1))
    :links (for [i 1 ?extra.count]
             (write-field bytes (. value i) :link (+ offset (* ?extra.step (- i 1)))))
    :numbers (for [i 1 ?extra.count]
               (write-number bytes ?extra.kind (+ offset (* ?extra.step (- i 1))) (. value i)))
    :choice (set (. bytes offset) (find-choice ?extra value))
    :short-link (set (. bytes offset) (if value (- value 1) no-short-link))
    :nation (write-number bytes :link offset (get-nation-number value))
    :date (do (set (. bytes offset) value.day)
              (set (. bytes (+ offset 1)) value.month)
              (set (. bytes (+ offset 2)) value.year))
    :pair (set (. bytes offset) (bit.bor (bit.band (. bytes offset)
                                                   (bit.bnot (bit.lshift 3 ?extra)))
                                         (bit.lshift (bit.band value 3) ?extra)))
    _ (write-number bytes kind offset value)))

(local optional-kinds {:link true :short-link true})
(local readers (setmetatable {} {:__mode :k}))       ; for each layout, how to read its fields

(fn make-reader [layout]
  "The metatable of records of this layout. The links are listed apart: they are read at once, so
that one that is taken away later stays nil."
  (let [fields (collect [_ [name kind &as field] (ipairs layout)]
                 (when (not (. optional-kinds kind)) (values name field)))]
    {:links (icollect [_ [_ kind &as field] (ipairs layout)]
              (when (. optional-kinds kind) field))
     :__index (fn [record name]
                (let [?field (. fields name)]
                  (when ?field
                    (let [[_ kind offset ?extra] ?field
                          bytes (ffi.cast "const uint8_t*" (rawget record :bytes))
                          value (read-field bytes kind offset ?extra)]
                      (rawset record name value)
                      value))))}))

(fn read [layout data]
  "The record in the string `data`."
  (when (not (. readers layout)) (set (. readers layout) (make-reader layout)))
  (let [bytes (ffi.cast "const uint8_t*" data)
        reader (. readers layout)
        record {:bytes data}]
    (each [_ [name kind offset] (ipairs reader.links)]
      (set (. record name) (read-field bytes kind offset)))
    (setmetatable record reader)))

(fn write [layout record]
  "The bytes of a record, as a string."
  (let [size (length record.bytes)
        bytes (ffi.new "uint8_t[?]" size)]
    (ffi.copy bytes record.bytes size)
    (each [_ [name kind offset ?extra] (ipairs layout)]
      (write-field bytes (. record name) kind offset ?extra))
    (ffi.string bytes size)))

{: read : write}
