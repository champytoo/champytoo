;; controls.fnl -- What can be clicked on the original's current screen.
;;
;; Every screen fills in one table of areas, and one routine compares the mouse with it.

(local memory (require :host.memory))
(local layout (require :host.layout))

(local controls-at 0xA0606C)
(local control-size 22)
(local control-count 150)
(local active-at 10)
(local none -1)
(local no-color -1)

(fn list-controls [guest]
  "The areas in force: `:number`, the value the original gives a click there, and the rectangle."
  (let [controls []]
    (for [number 0 (- control-count 1)]
      (let [at (+ controls-at layout.slide (* number control-size))
            read (fn [offset] (memory.read-i16 guest (+ at offset)))]
        (when (not= 0 (read active-at))
          (table.insert controls {: number :x (read 0) :y (read 2) :width (read 4)
                                  :height (read 6)}))))
    controls))

(fn add-control [guest {: number : x : y : width : height : color}]
  "Let an area be clicked. No player, manager or person belongs to it, and it cannot be dragged."
  (let [at (+ controls-at layout.slide (* number control-size))]
    (each [i value (ipairs [x y width height (or color no-color) 1 none none none 0 0])]
      (memory.write-u16 guest (+ at (* 2 (- i 1))) value))))

{: list-controls : add-control}
