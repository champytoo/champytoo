;; grid.fnl -- Share a stretch of the page among columns or rows.

(fn split [start size weights]
  "The stretch from `start` in parts as large as their weights, as `{:start :size}`. Pixels that are
left over go to the first parts, one each."
  (let [total (accumulate [sum 0 _ weight (ipairs weights)] (+ sum weight))
        sizes (icollect [_ weight (ipairs weights)] (math.floor (/ (* size weight) total)))
        left (accumulate [left size _ part (ipairs sizes)] (- left part))]
    (var at start)
    (icollect [i part (ipairs sizes)]
      (let [grown (if (<= i left) (+ part 1) part)
            place {:start at :size grown}]
        (set at (+ at grown))
        place))))

(fn split-evenly [start size count]
  "The stretch from `start` in `count` equal parts."
  (split start size (fcollect [_ 1 count] 1)))

{: split : split-evenly}
