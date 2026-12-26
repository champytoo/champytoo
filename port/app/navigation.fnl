;; navigation.fnl -- Which control lies in a direction, for moving without a mouse.

(local sideways-cost 3)      ; a control straight ahead beats a nearer one off to the side
(local steps {:left [-1 0] :right [1 0] :up [0 -1] :down [0 1]})

(fn get-middle [{: x : y : width : height}]
  "The middle of a control."
  (values (+ x (math.floor (/ width 2))) (+ y (math.floor (/ height 2)))))

(fn covers? [control x y]
  "Is this place on the control?"
  (and (<= control.x x) (< x (+ control.x control.width))
       (<= control.y y) (< y (+ control.y control.height))))

(fn get-gap [place start size]
  "How far a place is from a stretch along one axis; 0 inside it."
  (math.max 0 (- start place) (- place (+ start size -1))))

(fn get-cost [control x y [step-x step-y]]
  "How far away a control is in a direction, or nil if it is not in that direction."
  (let [(middle-x middle-y) (get-middle control)
        ahead (+ (* step-x (- middle-x x)) (* step-y (- middle-y y)))
        aside (if (= step-x 0) (get-gap x control.x control.width)
                  (get-gap y control.y control.height))]
    (when (and (< 0 ahead) (not (covers? control x y)))
      (+ ahead (* sideways-cost aside)))))

(fn find-next [controls x y direction]
  "The control to go to from a place in a `direction`, or nil."
  (var ?best nil)
  (var best-cost math.huge)
  (each [_ control (ipairs controls)]
    (let [?cost (get-cost control x y (. steps direction))]
      (when (and ?cost (< ?cost best-cost))
        (set best-cost ?cost)
        (set ?best control))))
  ?best)

{: find-next : get-middle}
