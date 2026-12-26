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

{: describe : shorten}
