;; rating.fnl -- How well someone played, as a mark out of ten.

(fn describe [hundredths]
  "A rating with two decimals, such as `7.25`."
  (string.format "%d.%02d" (math.floor (/ hundredths 100)) (% hundredths 100)))

{: describe}
