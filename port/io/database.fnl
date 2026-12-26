;; database.fnl -- Read a `.DB1` database: a header that names every field, then the records.

(local text (require :io.text))

(local text-kind 1)
(local count-size 2)
(local skipped-size 4)           ; after the count; the game skips it too
(local not-set "^%z*\xFF$")       ; as a pattern

(fn read-u16 [data at]
  "The unsigned 16-bit number at place `at` of a string."
  (let [(low high) (data:byte at (+ at 1))]
    (+ low (* 256 high))))

(fn read-number [bytes]
  "A number in base 128, highest digit first; nil if it is not set."
  (when (not (bytes:find not-set))
    (accumulate [sum 0 digit (bytes:gmatch ".")] (+ (* 128 sum) (digit:byte)))))

(fn read-text [bytes]
  "A text that is filled up to a fixed width."
  (text.decode (pick-values 1 (: (bytes:match "^[^%z]*") :gsub "%s+$" ""))))

(fn read-header [data]
  "The fields as `{:name :text? :size}`, and the place after them."
  (let [fields []]
    (var at (+ 1 count-size))
    (for [_ 1 (read-u16 data 1)]
      (let [after (+ at 1 (data:byte at))
            (kind size) (data:byte after (+ after 1))]
        (table.insert fields {:name (data:sub (+ at 1) (- after 1)) :text? (= kind text-kind)
                              : size})
        (set at (+ after 4))))
    (values fields at)))

(fn read [data]
  "The records as tables, by the names that the file gives its fields."
  (let [(fields start) (read-header data)
        count (read-number (data:sub start (+ start 1)))]
    (var at (+ start count-size skipped-size))
    (fcollect [_ 1 count]
      (collect [_ {: name : text? : size} (ipairs fields)]
        (let [bytes (data:sub at (+ at size -1))]
          (set at (+ at size))
          (values name (if text? (read-text bytes) (read-number bytes))))))))

{: read}
