## Months as text.

import std/strutils
import languages

func monthName*(month: range[1 .. 12]): string =
  case month
  of 1: tr("January", context = "a month")
  of 2: tr("February", context = "a month")
  of 3: tr("March", context = "a month")
  of 4: tr("April", context = "a month")
  of 5: tr("May", context = "a month")
  of 6: tr("June", context = "a month")
  of 7: tr("July", context = "a month")
  of 8: tr("August", context = "a month")
  of 9: tr("September", context = "a month")
  of 10: tr("October", context = "a month")
  of 11: tr("November", context = "a month")
  of 12: tr("December", context = "a month")

func shortMonthName*(month: range[1 .. 12]): string =
  ## Such as `Jun`.
  case month
  of 1: tr("Jan", context = "a month in short")
  of 2: tr("Feb", context = "a month in short")
  of 3: tr("Mar", context = "a month in short")
  of 4: tr("Apr", context = "a month in short")
  of 5: tr("May", context = "a month in short")
  of 6: tr("Jun", context = "a month in short")
  of 7: tr("Jul", context = "a month in short")
  of 8: tr("Aug", context = "a month in short")
  of 9: tr("Sep", context = "a month in short")
  of 10: tr("Oct", context = "a month in short")
  of 11: tr("Nov", context = "a month in short")
  of 12: tr("Dec", context = "a month in short")

func describeYear*(year: int): string = align($(year mod 100), 2, '0')
  ## Its last two digits.

func describeSeason*(year: int): string =
  ## A season by the year that it began in, such as `1997/8`.
  $year & "/" & $((year + 1) mod 10)

func describeMonth*(month, year: int): string =
  ## Such as `June '99`.
  tr("{month} '{year}", month = month.monthName, year = year.describeYear)

func shortenMonth*(month, year: int): string =
  ## Such as `Jun '99`.
  tr("{month} '{year}", month = month.shortMonthName, year = year.describeYear)
