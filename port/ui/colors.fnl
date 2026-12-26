;; colors.fnl -- The colors of everything but photos, by their place in the palette.
;;
;; From 128 on, the palette is the same on every page. After black, white and three more come groups
;; of five shades of one color, each darker than the one before.

(local first 128)
(local group-size 5)

(local colors {:black first
               :white 129
               :silver 130
               :bright-red 135
               :red 136
               :orange 138
               :yellow 143
               :soft-yellow 144
               :gold 145
               :green 148
               :dark-green 152
               :darkest-green 154
               :blue 155
               :dark-blue 156
               :darkest-blue 157
               :pale-gray 163
               :light-gray 164
               :gray 165
               :dark-gray 166
               :light-cyan 169
               :cyan 170
               :dark-cyan 171
               :photo-black 255})   ; the last one of each photo

(local plain {colors.white true colors.silver true})      ; these have no other shades

(fn lighten [color steps]
  "Up to so many shades lighter, within the group; for black it is a very dark green."
  (if (. plain color) color
      (= color colors.black) colors.darkest-green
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
