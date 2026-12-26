;; money.fnl -- Amounts of money as text, in pounds.

(local thousand 1000)

(fn describe [amount]
  "With a comma after each three digits, such as `£1,250`."
  (let [digits (string.format "%d" amount)
        grouped (-> (digits:reverse) (: :gsub "(%d%d%d)" "%1,") (: :reverse) (: :gsub "^,"  ""))]
    (.. "£" grouped)))

(fn shorten [amount]
  "In thousands, millions or billions, such as `£1.25m`."
  (let [(unit letter) (if (< amount (^ thousand 1)) (values 1 "")
                          (< amount (^ thousand 2)) (values thousand "k")
                          (< amount (^ thousand 3)) (values (^ thousand 2) "m")
                          (values (^ thousand 3) "B"))
        whole (math.floor (/ amount unit))
        rest (math.floor (/ (% amount unit) (/ unit thousand)))
        decimals (if (< unit (^ thousand 2)) ""
                     (pick-values 1 (: (string.format ".%03d" rest) :gsub "%.?0*$" "")))]
    (.. "£" whole decimals letter)))

(fn describe-price [amount]
  "What someone costs, in short."
  (if (= amount 0) "Free" (shorten amount)))

;; For amounts below each limit, what they are rounded to.
(local steps [[1000 100] [100000 1000] [250000 10000] [1000000 25000] [5000000 100000]
              [25000000 250000] [100000000 1000000] [500000000 10000000] [1000000000 50000000]
              [5000000000 200000000] [math.huge 500000000]])

(fn round-down [amount]
  "A little less, as a number that is easy to read."
  (let [step (accumulate [?found nil _ [limit step] (ipairs steps) &until ?found]
               (when (< amount limit) step))]
    (* step (math.floor (/ amount step)))))

{: describe : shorten : describe-price : round-down}
