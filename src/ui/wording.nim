## Numbers, money, dates and times in words.

import std/strutils
import ../sim/calendar
import languages

# --- Switches ---

func onOrOff*(isOn: bool): string =
  ## Whether an option is turned on.
  if isOn: tr("On", context = "an option") else: tr("Off", context = "an option")

# --- Numbers ---
# Numbers and places as words, and with their endings.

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
  ## A number up to 99 in words, and any other in digits.
  if number notin 0 .. 99: $number
  elif number < 20: number.spellSmall
  elif number mod 10 == 0: spellTens(number div 10)
  else: tr("{tens}-{ones}", context = "a number such as twenty-one",
           tens = spellTens(number div 10), ones = spellSmall(number mod 10))

func numberWord*(number: int): string =
  ## How many there are of something, such as `no` or `two`.
  if number == 0: tr("no", context = "a number of things, such as: no goals") else: number.spell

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

# --- Money ---
# Amounts of money as text, in pounds.

const (thousand, million, billion) = (1e3, 1e6, 1e9)

func groupDigits*(number: int): string = insertSep($number, ',')
  ## With a comma after each three digits, such as `1,250`.

func describeMoney*(amount: float): string =
  ## In full, such as `£1,250`.
  "£" & groupDigits(int(amount))

func describeAmount*(amount: float): string =
  ## The same, but nothing at all for 0.
  if amount == 0: "" else: describeMoney(amount)

func countIn(amount, unit: float): string =
  ## How many millions or billions an amount is, with up to three decimals.
  let whole = int(amount / unit)
  let rest = int((amount - float(whole) * unit) / (unit / 1000))
  ($whole & "." & align($rest, 3, '0')).strip(leading = false, chars = {'0'})
    .strip(leading = false, chars = {'.'})

func shortenMoney*(amount: float): string =
  ## In thousands, millions or billions, such as `£1.25m`.
  if amount >= billion: tr("£{amount}B", context = "billions", amount = amount.countIn(billion))
  elif amount >= million: tr("£{amount}m", context = "millions", amount = amount.countIn(million))
  elif amount >= thousand:
    tr("£{amount}k", context = "thousands", amount = int(amount / thousand))
  else: "£" & $int(amount)

func describePrice*(amount: float): string =
  ## What someone costs, in short.
  if amount == 0: tr("Free", context = "what a player costs") else: shortenMoney(amount)

# --- Dates ---
# Days, months and seasons, and how long something takes.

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

func weekdayName(weekday: Weekday): string =
  case weekday
  of sunday: tr"Sunday"
  of monday: tr"Monday"
  of tuesday: tr"Tuesday"
  of wednesday: tr"Wednesday"
  of thursday: tr"Thursday"
  of friday: tr"Friday"
  of saturday: tr"Saturday"

func describeYear*(year: int): string = align($(year mod 100), 2, '0')
  ## Its last two digits.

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
  $date.day & "." & $date.month & "." & date.year.describeYear

func describeLong*(weekday: Weekday; date: Date): string =
  ## Such as `Wednesday 16th July 1997`.
  tr("{weekday} {day} {month} {year}", weekday = weekday.weekdayName, day = date.day.ordinalDay,
     month = date.month.monthName, year = date.year)

func describeMatchDay*(date: Date): string =
  ## When a match is, such as `Saturday 9th August`.
  tr("{weekday} {day} {month}", weekday = date.weekday.weekdayName, day = date.day.ordinalDay,
     month = date.month.monthName)

func describeSeason*(year: int): string =
  ## A season by the year that it began in, such as `1997/8`.
  $year & "/" & $((year + 1) mod 10)

func describeMonth*(month, year: int): string =
  ## Such as `June '99`.
  tr("{month} '{year}", month = month.monthName, year = year.describeYear)

func shortenMonth*(month, year: int): string =
  ## Such as `Jun '99`.
  tr("{month} '{year}", month = month.shortMonthName, year = year.describeYear)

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
