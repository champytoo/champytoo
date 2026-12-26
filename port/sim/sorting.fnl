;; sorting.fnl -- Put a list in order the way the original does it.
;;
;; That decides which one of two equals comes first, and so what the player sees.

(fn sort-by-swapping [list first?]
  "Sort a list and return it. `first?` tells whether one has to be before another."
  (for [i 1 (- (length list) 1)]
    (for [j (+ i 1) (length list)]
      (when (first? (. list j) (. list i))
        (set ((. list i) (. list j)) (values (. list j) (. list i))))))
  list)

{: sort-by-swapping}
