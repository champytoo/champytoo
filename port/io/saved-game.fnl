;; saved-game.fnl -- Read the files of a slot of the original as one table, and write them again.
;;
;; Each file is a row of parts, in the order of the original's own routines for saving:
;;
;;     {:list :players :count :i16 :texts [...] :size 360 :fields [...]}
;;                            how many records there are; then for each its texts and its bytes.
;;                            If `:count` is a number, there are always so many
;;     {:record :date :size 3 :fields [...]}      one record
;;     {:rest :fixtures :size 505500}             bytes that nobody has named yet
;;
;; A name such as `:at-a44978` says where the original keeps something whose meaning is not known.

(local layouts (require :io.layouts))
(local record (require :io.record))
(local text (require :io.text))

(local count-sizes {:i16 2 :i32 4})
(local length-size 2)

(fn rest [name size]
  "A part that is kept as it is."
  {:rest name : size})

(local files
       {:nmdata [{:list :names :count :i32 :texts [:text] :size 13 :fields layouts.name}
                 (rest :name-order 180000)]
        :gndata [(rest :at-a44978 1) (rest :at-a44971 1)
                 {:record :weekday :size 1 :fields [[:number :u8 0]]}    ; 1 is Sunday
                 {:record :day :size 1 :fields [[:number :u8 0]]}
                 {:record :month :size 1 :fields [[:number :u8 0]]}
                 {:record :year :size 1 :fields [[:number :u8 0]]}       ; from 1900
                 (rest :at-a44975 1) (rest :at-a44976 1) (rest :at-8bc5d0 0x1A0)
                 (rest :at-a3af7a 2) (rest :at-a4496b 1) (rest :at-a44969 1)
                 (rest :at-a4496d 1) (rest :at-a448fb 9) (rest :at-a3af78 2)
                 (rest :at-a4496a 1) (rest :at-a44973 1) (rest :at-8bc5c8 8)
                 (rest :at-97f690 0x14) (rest :at-a44972 1)]
        :fxdata [(rest :at-1f3aa0 0x340) (rest :at-a3af36 2) (rest :at-a3af2e 2)
                 (rest :at-97f6a4 0x7B69C) (rest :at-562c60 0x5140)]
        :trdata [(rest :at-f9850 84000) (rest :at-a3af26 2) (rest :at-a08168 0x32D7A)
                 (rest :at-a3af24 2)]
        :awdata [(rest :at-a3bcd4 0x61CB) (rest :at-a3b62c 0x685) (rest :at-10e070 0x900)]
        :cpdata [{:list :competitions :count :i16 :size 0x7D4 :fields []
                  :texts [:code :english-code :short-name :long-name :picture]}
                 (rest :at-152698 0x20670)]
        :tmdata [{:list :clubs :count :i16 :size 0x5BA :fields layouts.club
                  :texts [:long-name :short-name :english-short-name :english-long-name
                          :description :city :stadium]}
                 (rest :at-1e8ec0 0x11F8) (rest :at-a433a8 0x19)]
        :pldata [{:list :players :count :i16 :texts [:first-name :second-name] :size 0x168
                  :fields layouts.player}]
        :mgdata [{:list :managers :count :i16 :texts [:first-name :second-name] :size 0x27
                  :fields layouts.manager}
                 {:record :human-managers :size 1 :fields [[:number :u8 0]]}
                 {:list :humans :count 16 :texts [] :size 0x11FB :fields layouts.human}]})

(fn get-file-name [name slot]
  "What the original calls a file of a slot."
  (.. name slot ".s16"))

(fn make-reader [data]
  "A function that takes the next bytes of `data`, and one that tells if all are taken."
  (var at 1)
  (values (fn [size]
            (let [bytes (data:sub at (+ at size -1))]
              (assert (= size (length bytes)) "the file is too short")
              (set at (+ at size))
              bytes))
          (fn [] (< (length data) at))))

(fn read-size [take kind]
  "A number in front of something: how many or how long."
  (if (= :number (type kind)) kind
      (. (record.read [[:size kind 0]] (take (. count-sizes kind))) :size)))

(fn write-size [size kind]
  "Such a number as bytes."
  (if (= :number (type kind)) ""
      (record.write [[:size kind 0]] {:bytes (string.rep "\0" (. count-sizes kind)) : size})))

(fn read-item [take {: texts : size : fields}]
  "One record of a list, with its texts."
  (let [words (icollect [_ _ (ipairs texts)] (text.decode (take (read-size take :i16))))
        item (record.read fields (take size))]
    (each [i name (ipairs texts)] (set (. item name) (. words i)))
    item))

(fn write-item [{: texts : fields} item]
  "The bytes of such a record."
  (let [parts (icollect [_ name (ipairs texts)]
                (let [bytes (text.encode (. item name))]
                  (.. (write-size (length bytes) :i16) bytes)))]
    (table.insert parts (record.write fields item))
    (table.concat parts)))

(fn read-part [take part]
  "The name of a part, and what the file has for it."
  (if part.list (values part.list (fcollect [_ 1 (read-size take part.count)]
                                    (read-item take part)))
      part.record (values part.record (record.read part.fields (take part.size)))
      (values part.rest (take part.size))))

(fn write-part [game part]
  "The bytes of a part."
  (if part.list (let [items (. game part.list)]
                  (.. (write-size (length items) part.count)
                      (table.concat (icollect [_ item (ipairs items)] (write-item part item)))))
      part.record (record.write part.fields (. game part.record))
      (. game part.rest)))

(fn read [read-file slot]
  "The game saved in a slot. `read-file` returns the contents of a file by its name."
  (let [game {}]
    (each [name parts (pairs files)]
      (let [(take finished?) (make-reader (read-file (get-file-name name slot)))]
        (each [_ part (ipairs parts)]
          (let [(part-name value) (read-part take part)]
            (set (. game part-name) value)))
        (assert (finished?) (.. "there is more in the file " name))))
    game))

(fn write [game slot]
  "The contents of the slot's files, by file name."
  (collect [name parts (pairs files)]
    (values (get-file-name name slot)
            (table.concat (icollect [_ part (ipairs parts)] (write-part game part))))))

{: read : write}
