;; colors.fnl -- The colors of everything but photos, by their place in the palette.
;;
;; From 128 on, the palette is the same on every page. After black, white and three more come groups
;; of five shades of one color, each darker than the one before.

(local first 128)
(local group-size 5)

(local colors {:black first
               :white 129
               :silver 130
               :orange 138
               :yellow 143
               :soft-yellow 144
               :dark-green 152
               :light-gray 164
               :gray 165
               :dark-gray 166})

(local plain {colors.white true colors.silver true})      ; these have no other shades

(fn lighten [color steps]
  "Up to so many shades lighter, within the group."
  (if (. plain color) color
      (- color (math.min steps (% (- color first) group-size)))))

(fn darken [color steps]
  "Up to so many shades darker, within the group; below the darkest shade there is only black."
  (let [left (- group-size 1 (% (- color first) group-size))]
    (if (. plain color) colors.silver
        (= color colors.black) color
        (= left 0) colors.black
        (+ color (math.min steps left)))))

(set colors.lighten lighten)
(set colors.darken darken)
colors
