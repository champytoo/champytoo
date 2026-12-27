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

func describeMonth*(month, year: int): string =
  ## Such as `June '99`.
  monthNames[month - 1] & " '" & describeYear(year)

func shortenMonth*(month, year: int): string =
  ## Such as `Jun '99`.
  shortMonthName(month) & " '" & describeYear(year)
