## Dates, how much time is between them, and the days of a season that plans are made for.

import lists
import std/times except Month

# --- Dates ---

type
  Date* = object
    year*, month*, day*: int
  Weekday* = enum
    sunday = "Sun", monday = "Mon", tuesday = "Tue", wednesday = "Wed", thursday = "Thu",
    friday = "Fri", saturday = "Sat"

const
  noYear* = 1900 ## stands for a year that nobody has written down
  longAgo* = Date(year: noYear) ## the same for a date
  weekend* = {saturday, sunday}

func monthDays*(year, month: int): int = getDaysInMonth(mJan.after(month - 1), year)

func dayNumber(date: Date): int =
  ## The days since the end of 1899. A date that does not exist is counted on from the month before.
  result = date.day + 365 * (date.year - 1900)
  for year in 1900 ..< date.year:
    if isLeapYear(year): inc result
  for month in 1 ..< date.month: result += monthDays(date.year, month)

func isSameDayOfYear*(one, other: Date): bool =
  ## Are they the same but for the year? In the calendar of one season that says enough.
  (one.month, one.day) == (other.month, other.day)

func `<`*(one, other: Date): bool = one.dayNumber < other.dayNumber

func `<=`*(one, other: Date): bool = one.dayNumber <= other.dayNumber

func daysUntil*(start, finish: Date): int =
  ## The days from one date to another, or 0 if that is not later.
  max(0, finish.dayNumber - start.dayNumber)

func monthsUntil*(start, finish: Date): int =
  ## The months from the one that a date is in to that of another, or 0 if that is not later.
  max(0, finish.month - start.month + 12 * (finish.year - start.year))

func yearsUntil*(start, finish: Date): int =
  ## The whole years from one date to another, such as an age.
  let isBefore = (finish.month, finish.day) < (start.month, start.day)
  finish.year - start.year - (if isBefore: 1 else: 0)

func weekday*(date: Date): Weekday = sunday.turned(date.dayNumber)
  ## 1900 began on a Monday.

func dayAfter*(date: Date): Date =
  ## The date one day later.
  if date.day < monthDays(date.year, date.month):
    Date(year: date.year, month: date.month, day: date.day + 1)
  elif date.month < 12: Date(year: date.year, month: date.month + 1, day: 1)
  else: Date(year: date.year + 1, month: 1, day: 1)

func dayBefore*(date: Date): Date =
  ## The date one day earlier.
  if date.day > 1: return Date(year: date.year, month: date.month, day: date.day - 1)
  let (year, month) = if date.month > 1: (date.year, date.month - 1) else: (date.year - 1, 12)
  Date(year: year, month: month, day: monthDays(year, month))

func daysLater*(date: Date; days: int): Date =
  ## The date so many days later, or earlier if there are less than 0.
  result = date
  for _ in 1 .. abs(days): result = if days > 0: result.dayAfter else: result.dayBefore

# --- Season days ---
# Days of the season that plans are made for, whichever year it is, and the holidays in it.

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

func seasonOf*(date: Date): int =
  ## The year in which the season of a date began.
  if date < seasonStart.dateIn(date.year): date.year - 1 else: date.year

func dateFor*(day: SeasonDay; season: int): Date =
  ## The date that has the same weekday as it is planned for.
  let date = day.dateIn(season)
  let isAfterLeapDay = not (day < on(29, 2)) and day < seasonStart and not date.year.isLeapYear
  date.daysLater(shifts[seasonStart.dateIn(season).weekday] + ord(isAfterLeapDay))

func nextWorkingDay*(date: Date): Date =
  ## The first day after a date that is not on a weekend.
  result = date.dayAfter
  while result.weekday in weekend: result = result.dayAfter

func isEasterMonday(date: Date): bool =
  ## The one after the second Friday in April. That is not always when Easter is.
  if date.month != 4 or date.weekday != monday: return false
  let friday = date.daysLater(-3)
  friday.month == 4 and friday.day in 8 .. 14

func isChristmas*(date: Date): bool = date.month == 12 and date.day in 24 .. 25
  ## Is it one of the days on which nobody plays?

func isHoliday*(date: Date; forgetsNewYear = false): bool =
  ## Do leagues play on such a day even if it is not a Saturday? The original knows the Monday after
  ## a New Year's Day on a weekend, but forgot New Year's Day itself.
  case date.month
  of 12: date.day == 26 or date.day == 27 and date.dayBefore.dayBefore.weekday in weekend
  of 1:
    let newYear = Date(year: date.year, month: 1, day: 1).weekday
    case newYear
    of saturday: date.day == 3
    of sunday: date.day == 2
    else: date.day == 1 and not forgetsNewYear
  of 4: date.isEasterMonday
  of 5: date.weekday == monday and date.day <= 7
  else: false
