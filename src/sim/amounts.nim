## Amounts of money that people like to name.

const
  (leastWage*, mostWage*) = (100.0, 50_000.0) ## of anybody, for a week

  # For amounts below each limit, what they are rounded to.
  steps = [(limit: 1e3, step: 100.0), (1e5, 1e3), (2.5e5, 1e4), (1e6, 2.5e4), (5e6, 1e5),
           (2.5e7, 2.5e5), (1e8, 1e6), (5e8, 1e7), (1e9, 5e7), (5e9, 2e8), (Inf, 5e8)]

func roundDown*(amount: float): float =
  ## A little less, as a number that is easy to read. This does not divide by the step: an amount a
  ## last digit below such a number would come out a whole step lower than in the original.
  for (limit, step) in steps:
    if amount < limit: return step * float(int(amount * (1 / step)))
  0.0

func stepFrom*(amount, step: float): float =
  ## The next such number, in the direction of a step.
  var exact = amount
  result = amount
  while result == amount:
    exact += step
    result = roundDown(exact)
