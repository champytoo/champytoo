;; calendar.fnl -- Count days and months. A date is `{:day :month :year}`; years count from 1900.

(local month-days [31 28 31 30 31 30 31 31 30 31 30 31])

(fn leap-year? [year]
  "Does February have 29 days?"
  (let [full (+ 1900 year)]
    (and (= 0 (% full 4)) (or (not= 0 (% full 100)) (= 0 (% full 400))))))

(fn count-month-days [{: month : year}]
  "How many days a month has."
  (if (and (= month 2) (leap-year? year)) 29 (. month-days month)))

(fn number-day [{: day : month : year}]
  "The days since the end of 1899."
  (var sum (+ day (* 365 year)))
  (for [earlier 0 (- year 1)] (when (leap-year? earlier) (set sum (+ sum 1))))
  (for [earlier 1 (- month 1)]
    (set sum (+ sum (count-month-days {:month earlier : year}))))
  sum)

(fn count-days [from to]
  "The days from one date to another, or 0 if that is not later."
  (math.max 0 (- (number-day to) (number-day from))))

(fn count-months [from to]
  "The months from the one that a date is in to that of another, or 0 if that is not later."
  (math.max 0 (+ (- to.month from.month) (* 12 (- to.year from.year)))))

(fn count-years [from to]
  "The whole years from one date to another, such as an age."
  (let [before? (or (< to.month from.month) (and (= to.month from.month) (< to.day from.day)))]
    (- to.year from.year (if before? 1 0))))

(fn later? [one other]
  "Is one date after another?"
  (< (number-day other) (number-day one)))

(fn get-day-before [{: day : month : year}]
  "The date one day earlier."
  (if (< 1 day) {:day (- day 1) : month : year}
      (let [before (if (< 1 month) {:month (- month 1) : year} {:month 12 :year (- year 1)})]
        (set before.day (count-month-days before))
        before)))

{: count-days : count-months : count-years : later? : get-day-before}
