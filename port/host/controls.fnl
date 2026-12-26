;; controls.fnl -- What can be clicked on the original's current screen.
;;
;; Every screen fills in one table of areas, and one routine compares the mouse with it.

(local memory (require :host.memory))
(local layout (require :host.layout))

(local controls-at 0xA0606C)
(local control-size 22)
(local control-count 150)
(local active-at 10)
(local draggable-at 18)
(local opens-players 0xA3AF82)       ; whether this page has controls that do
(local opens-clubs 0xA3AF86)
(local page-counts [0xA4495E 0xA44962 0xA44963 0xA44964])  ; of competition, manager, player, club
(local none -1)
(local no-color -1)
(local glass -2)                 ; a box that the photo is seen through

(fn read-control [guest number]
  "The number and the rectangle of a control, whether it is in force or not."
  (let [at (+ controls-at layout.slide (* number control-size))
        read (fn [offset] (memory.read-i16 guest (+ at offset)))]
    {: number :x (read 0) :y (read 2) :width (read 4) :height (read 6)
     :active? (not= 0 (read active-at))}))

(fn list-controls [guest]
  "The areas in force: `:number`, the value the original gives a click there, and the rectangle."
  (let [controls []]
    (for [number 0 (- control-count 1)]
      (let [control (read-control guest number)]
        (when control.active? (table.insert controls control))))
    controls))

(fn get-color [?color]
  "How the original writes the color of a control's box."
  (if (= ?color :glass) glass (or ?color no-color)))

(fn get-index [?place]
  "How the original counts what is at a place of a list."
  (if ?place (- ?place 1) none))

(fn add-control [guest {: number : x : y : width : height : color :club ?club :player ?player
                        :draggable? ?draggable :resting? ?resting}]
  "Let an area be clicked. That opens the page of a `:club` or `:player` that belongs to it. One
that is `:resting?` does nothing until it is woken."
  (let [at (+ controls-at layout.slide (* number control-size))]
    (each [i value (ipairs [x y width height (get-color color) (if ?resting 0 1)
                            (get-index ?club) (get-index ?player) none (if ?draggable 1 0) 0])]
      (memory.write-u16 guest (+ at (* 2 (- i 1))) value))
    (each [address wanted (pairs {opens-players ?player opens-clubs ?club})]
      (when wanted (memory.write-u16 guest (+ address layout.slide) 1)))))

(fn draggable? [guest number]
  "Is it a control that is dragged rather than clicked?"
  (not= 0 (memory.read-u16 guest (+ controls-at layout.slide (* number control-size)
                                    draggable-at))))

(fn read-page-counts [guest]
  "How many pages of each kind are open, one on top of the other. The original limits that."
  (icollect [_ address (ipairs page-counts)] (. guest.bytes (+ address layout.slide))))

(fn write-page-counts [guest counts]
  "Set how many pages of each kind are open."
  (each [i address (ipairs page-counts)]
    (set (. guest.bytes (+ address layout.slide)) (. counts i))))

{: read-control : list-controls : add-control : draggable? : read-page-counts : write-page-counts}
