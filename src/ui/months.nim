## Months as text.

import std/strutils

const
  monthNames* = ["January", "February", "March", "April", "May", "June", "July", "August",
                "September", "October", "November", "December"]
  shortLength = 3

func shortMonthName*(month: int): string = monthNames[month - 1][0 ..< shortLength]
  ## Such as `Jun`.

func describeYear*(year: int): string = align($(year mod 100), 2, '0')
  ## Its last two digits.

func describeSeason*(year: int): string =
  ## A season by the year that it began in, such as `1997/8`.
  $year & "/" & $((year + 1) mod 10)

func describeMonth*(month, year: int): string =
  ## Such as `June '99`.
  monthNames[month - 1] & " '" & describeYear(year)

func shortenMonth*(month, year: int): string =
  ## Such as `Jun '99`.
  shortMonthName(month) & " '" & describeYear(year)
