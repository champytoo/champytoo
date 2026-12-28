## When the rounds of a league are.

import ../[calendar, season_days, swap_sorting]

type IsFree* = proc (date: Date): bool {.noSideEffect.}
  ## Can a league play on a day?

const restingDays = [24, 25] ## of December

func isFor(date: Date; isMidweek, onSundays: bool): bool =
  ## Leagues play on Saturdays and on holidays, or on Sundays, and on Wednesdays if these are too
  ## few.
  if isMidweek: date.weekday == wednesday
  elif onSundays: date.weekday == sunday
  else: date.weekday == saturday or date.isHoliday

func findRounds*(first, last: Date; wanted: int; onSundays: bool; isFree: IsFree): seq[Date] =
  ## So many days for a league, in order. The day after each one is not free any more.
  for isMidweek in [false, true]:
    var date = first
    while result.len < wanted and date <= last:
      let isResting = date.month == 12 and date.day in restingDays
      if not isResting and date.isFor(isMidweek, onSundays) and isFree(date) and
          date.dayBefore notin result: result.add date
      date = date.dayAfter
  if result.len < wanted: raise newException(ValueError, "there are too few days for a league")
  result.sortBySwapping(proc (one, other: Date): bool = one < other)
