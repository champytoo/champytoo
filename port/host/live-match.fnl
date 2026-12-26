;; live-match.fnl -- Read the match that is played out of the original's memory, and change it.

(local layout (require :host.layout))
(local layouts (require :io.layouts))
(local memory (require :host.memory))
(local record (require :io.record))

(local facts {:start (+ layout.slide 0xA42B1C) :size 0x887})
(local entries {:start (+ layout.slide 0xA42B5D) :size 0x33 :count 16})    ; of the home side
(local side-size (* entries.size entries.count))
;; What the match itself keeps for each shirt: how well its wearer plays now.
(local levels {:start (+ layout.slide 0x10E972) :size 0xF5 :side-size 0xF50})
(local minute (+ layout.slide 0xA41EBC))
(local half (+ layout.slide 0xA41EBE))

(fn find-entry [side shirt]
  "Where the entry of a shirt is; the away side's follow those of the home side."
  (+ entries.start (if (= side :away) side-size 0) (* entries.size (- shirt 1))))

(fn read-entry [guest side shirt]
  "The entry of a shirt, with its `:level`."
  (let [entry (record.read layouts.match-player
                           (memory.read-string guest (find-entry side shirt) entries.size))]
    (set entry.level (memory.read-i16 guest (+ levels.start (* levels.size (- shirt 1))
                                               (if (= side :away) levels.side-size 0))))
    entry))

(fn read [guest]
  "The match, with `:home-entries` and `:away-entries` for each shirt, the `:minute` and the
`:half`."
  (let [facts-now (record.read layouts.live-match (memory.read-string guest facts.start facts.size))
        read-side (fn [side]
                    (fcollect [shirt 1 entries.count] (read-entry guest side shirt)))]
    (set facts-now.home-entries (read-side :home))
    (set facts-now.away-entries (read-side :away))
    (set facts-now.minute (memory.read-i16 guest minute))
    (set facts-now.half (. guest.bytes half))
    facts-now))

(fn write [guest changed]
  "Store a match that was changed; the clock cannot be."
  (memory.write-string guest facts.start (record.write layouts.live-match changed))
  (each [side list (pairs {:home changed.home-entries :away changed.away-entries})]
    (each [shirt entry (ipairs list)]
      (memory.write-string guest (find-entry side shirt)
                           (record.write layouts.match-player entry)))))

(fn keep [guest]
  "Remember the match as it is. Returns a function that brings it back."
  (let [kept (memory.read-string guest facts.start facts.size)]
    (fn [] (memory.write-string guest facts.start kept))))

{: read : write : keep}
