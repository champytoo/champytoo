;; record.fnl -- Turn records of fixed size into plain tables with named fields, and back.
;;
;; A layout is a list of fields `[name kind offset ?extra]`. The kinds:
;;
;;     :u8 :i16 :i32 :f64     a number
;;     :flag                  a byte that is 0 or 1, as false or true
;;     :link                  the place of another record in its list, or nil for none
;;     :date                  three bytes, as `{:day :month :year}`; the year counts from 1900
;;     :pair                  two bits of a byte; `?extra` is the number of the lower one
;;
;; Bytes that no field names stay in `bytes`, so that writing a record loses nothing.

(local ffi (require :ffi))

(local pointer-types {:u8 "uint8_t*" :i16 "int16_t*" :i32 "int32_t*" :f64 "double*"
                      :link "int16_t*"})

(fn read-number [bytes kind offset]
  "The number of this kind at `offset`."
  (tonumber (. (ffi.cast (. pointer-types kind) (+ bytes offset)) 0)))

(fn write-number [bytes kind offset value]
  "Store a number of this kind."
  (let [place (ffi.cast (. pointer-types kind) (+ bytes offset))]
    (set (. place 0) value)))

(fn read-field [bytes kind offset ?extra]
  "The value of one field."
  (case kind
    :flag (not= 0 (. bytes offset))
    :link (let [number (read-number bytes kind offset)]
            (when (not= number -1) (+ number 1)))       ; the original counts from 0
    :date {:day (. bytes offset) :month (. bytes (+ offset 1)) :year (. bytes (+ offset 2))}
    :pair (bit.band 3 (bit.rshift (. bytes offset) ?extra))
    _ (read-number bytes kind offset)))

(fn write-field [bytes value kind offset ?extra]
  "Store the value of one field, if it is another one than the bytes hold already."
  (case kind
    :flag (when (not= value (not= 0 (. bytes offset)))
            (set (. bytes offset) (if value 1 0)))
    :link (write-number bytes kind offset (if value (- value 1) -1))
    :date (do (set (. bytes offset) value.day)
              (set (. bytes (+ offset 1)) value.month)
              (set (. bytes (+ offset 2)) value.year))
    :pair (set (. bytes offset) (bit.bor (bit.band (. bytes offset)
                                                   (bit.bnot (bit.lshift 3 ?extra)))
                                         (bit.lshift (bit.band value 3) ?extra)))
    _ (write-number bytes kind offset value)))

(fn read [layout data]
  "The record in the string `data`."
  (let [bytes (ffi.cast "const uint8_t*" data)]
    (accumulate [record {:bytes data} _ [name kind offset ?extra] (ipairs layout)]
      (do (set (. record name) (read-field bytes kind offset ?extra))
          record))))

(fn write [layout record]
  "The bytes of a record, as a string."
  (let [size (length record.bytes)
        bytes (ffi.new "uint8_t[?]" size)]
    (ffi.copy bytes record.bytes size)
    (each [_ [name kind offset ?extra] (ipairs layout)]
      (write-field bytes (. record name) kind offset ?extra))
    (ffi.string bytes size)))

{: read : write}
