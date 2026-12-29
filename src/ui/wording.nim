## Numbers, days and times in words.

import std/strutils
import ../sim/calendar
import languages, months

func spellSmall(number: range[0 .. 19]): string =
  case number
  of 0: tr("zero", context = "a number")
  of 1: tr("one", context = "a number")
  of 2: tr("two", context = "a number")
  of 3: tr("three", context = "a number")
  of 4: tr("four", context = "a number")
  of 5: tr("five", context = "a number")
  of 6: tr("six", context = "a number")
  of 7: tr("seven", context = "a number")
  of 8: tr("eight", context = "a number")
  of 9: tr("nine", context = "a number")
  of 10: tr("ten", context = "a number")
  of 11: tr("eleven", context = "a number")
  of 12: tr("twelve", context = "a number")
  of 13: tr("thirteen", context = "a number")
  of 14: tr("fourteen", context = "a number")
  of 15: tr("fifteen", context = "a number")
  of 16: tr("sixteen", context = "a number")
  of 17: tr("seventeen", context = "a number")
  of 18: tr("eighteen", context = "a number")
  of 19: tr("nineteen", context = "a number")

func spellTens(tens: range[2 .. 9]): string =
  case tens
  of 2: tr("twenty", context = "a number")
  of 3: tr("thirty", context = "a number")
  of 4: tr("forty", context = "a number")
  of 5: tr("fifty", context = "a number")
  of 6: tr("sixty", context = "a number")
  of 7: tr("seventy", context = "a number")
  of 8: tr("eighty", context = "a number")
  of 9: tr("ninety", context = "a number")

func spell*(number: int): string =
  ## A number up to 99 in words.
  if number < 20: number.spellSmall
  elif number mod 10 == 0: spellTens(number div 10)
  else: tr("{tens}-{ones}", context = "a number such as twenty-one",
           tens = spellTens(number div 10), ones = spellSmall(number mod 10))

func spellOrdinal*(number: range[1 .. 10]): string =
  ## A place up to the tenth in words.
  case number
  of 1: tr("first", context = "a place, or which one it is")
  of 2: tr("second", context = "a place, or which one it is")
  of 3: tr("third", context = "a place, or which one it is")
  of 4: tr("fourth", context = "a place, or which one it is")
  of 5: tr("fifth", context = "a place, or which one it is")
  of 6: tr("sixth", context = "a place, or which one it is")
  of 7: tr("seventh", context = "a place, or which one it is")
  of 8: tr("eighth", context = "a place, or which one it is")
  of 9: tr("ninth", context = "a place, or which one it is")
  of 10: tr("tenth", context = "a place, or which one it is")

type OrdinalEnding = enum
  first, firstOfMore, second, third, other ## `1st` has its own, as in French only that one differs

func ordinalEnding(number: int; isWrongFrom111 = false): OrdinalEnding =
  if (if isWrongFrom111: number else: number mod 100) in 11 .. 13: other
  else:
    case number mod 10
    of 1: (if number == 1: first else: firstOfMore)
    of 2: second
    of 3: third
    else: other

func ordinal*(number: int; isWrongFrom111 = false): string =
  ## A place such as `1st` and `12th`. The original wrote `111st`.
  case number.ordinalEnding(isWrongFrom111)
  of first: tr("1st", context = "a place in a table")
  of firstOfMore: tr("{number}st", context = "a place in a table", number = number)
  of second: tr("{number}nd", context = "a place in a table", number = number)
  of third: tr("{number}rd", context = "a place in a table", number = number)
  of other: tr("{number}th", context = "a place in a table", number = number)

func ordinalDay*(day: int): string =
  ## A day of a month, such as `1st`. Many languages say that in another way than a place.
  case day.ordinalEnding
  of first: tr("1st", context = "a day of a month")
  of firstOfMore: tr("{day}st", context = "a day of a month", day = day)
  of second: tr("{day}nd", context = "a day of a month", day = day)
  of third: tr("{day}rd", context = "a day of a month", day = day)
  of other: tr("{day}th", context = "a day of a month", day = day)

func describeDay*(date: Date): string =
  ## A day of the year, such as `5th Jan`.
  tr("{day} {month}", day = date.day.ordinalDay, month = date.month.shortMonthName)

func describeLongDay*(date: Date): string =
  ## A day of the year, such as `5th of January`.
  tr("{day} of {month}", day = date.day.ordinalDay, month = date.month.monthName)

func describeMonth*(date: Date): string =
  ## Such as `January 1998`.
  tr("{month} {year}", month = date.month.monthName, year = date.year)

func shortDate*(date: Date): string =
  ## A date such as `5.1.98`.
  $date.day & "." & $date.month & "." & align($(date.year mod 100), 2, '0')

func describeAbsence*(days: int): string =
  ## About how long somebody will be out.
  if days <= 2: tr("a couple of days", context = "how long somebody is out")
  elif days <= 5: tr("a few days", context = "how long somebody is out")
  elif days <= 9: tr("about a week", context = "how long somebody is out")
  elif days <= 20: tr("a couple of weeks", context = "how long somebody is out")
  elif days <= 25: tr("a few weeks", context = "how long somebody is out")
  elif days <= 40: tr("about a month", context = "how long somebody is out")
  elif days <= 55: tr("about six weeks", context = "how long somebody is out")
  elif days <= 75: tr("a couple of months", context = "how long somebody is out")
  elif days <= 105: tr("about three months", context = "how long somebody is out")
  elif days <= 135: tr("about four months", context = "how long somebody is out")
  elif days <= 165: tr("about five months", context = "how long somebody is out")
  elif days <= 195: tr("about six months", context = "how long somebody is out")
  elif days <= 225: tr("about seven months", context = "how long somebody is out")
  elif days <= 255: tr("about eight months", context = "how long somebody is out")
  elif days <= 285: tr("about nine months", context = "how long somebody is out")
  elif days <= 315: tr("about ten months", context = "how long somebody is out")
  elif days <= 345: tr("about eleven months", context = "how long somebody is out")
  elif days <= 375: tr("about a year", context = "how long somebody is out")
  elif days <= 495: tr("about fifteen months", context = "how long somebody is out")
  elif days <= 585: tr("about eighteen months", context = "how long somebody is out")
  elif days <= 675: tr("about twenty-one months", context = "how long somebody is out")
  else: tr("about two years", context = "how long somebody is out")
