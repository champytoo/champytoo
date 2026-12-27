## Days of the season that plans are made for, whichever year it is, and the holidays in it.

import calendar

type SeasonDay* = object
  ## A day as it is in a plan. The plans are for a season that begins on a Wednesday and has a
  ## 29th of February.
  day*, month*: int

const
  seasonStart* = SeasonDay(day: 16, month: 7)
  shifts: array[Weekday, int] = [3, 2, 1, 0, -1, -2, -3]
    ## So many days later than planned is everything if the season begins on such a day.

func on*(day, month: int): SeasonDay = SeasonDay(day: day, month: month)

func `<`(one, other: SeasonDay): bool = (one.month, one.day) < (other.month, other.day)

func isOn*(date: Date; day: SeasonDay): bool = (date.month, date.day) == (day.month, day.day)

func dateIn*(day: SeasonDay; season: int): Date =
  ## The same day and month in the season that begins in a year.
  Date(year: (if day < seasonStart: season + 1 else: season), month: day.month, day: day.day)

func isLeapYear(year: int): bool = monthDays(year, 2) == 29

func dateFor*(day: SeasonDay; season: int): Date =
  ## The date that has the same weekday as it is planned for.
  let date = day.dateIn(season)
  let isAfterLeapDay = not (day < on(29, 2)) and day < seasonStart and not date.year.isLeapYear
  date.daysLater(shifts[seasonStart.dateIn(season).weekday] + ord(isAfterLeapDay))

func nextWorkingDay*(date: Date): Date =
  ## The first day after a date that is not on a weekend.
  result = date.dayAfter
  while result.weekday in {saturday, sunday}: result = result.dayAfter

func isEasterMonday(date: Date): bool =
  ## The one after the second Friday in April. That is not always when Easter is.
  if date.month != 4 or date.weekday != monday: return false
  let friday = date.daysLater(-3)
  friday.month == 4 and friday.day in 8 .. 14

func isHoliday*(date: Date): bool =
  ## Do leagues play on such a day even if it is not a Saturday?
  let weekday = date.weekday
  case date.month
  of 12: date.day == 26 or date.day == 27 and date.dayBefore.dayBefore.weekday in {sunday, saturday}
  of 1:
    let newYear = Date(year: date.year, month: 1, day: 1).weekday
    date.day == 2 and newYear == sunday or date.day == 3 and newYear == saturday
  of 4: date.isEasterMonday
  of 5: weekday == monday and date.day <= 7
  else: false
