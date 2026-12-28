## Dates, and how much time is between them.

import std/times except Month
import named_values

type
  Date* = object
    year*, month*, day*: int
  Weekday* = enum
    sunday = "Sun", monday = "Mon", tuesday = "Tue", wednesday = "Wed", thursday = "Thu",
    friday = "Fri", saturday = "Sat"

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
