## A date in words.

import ../sim/calendar
import languages, months, wording

func weekdayName(weekday: Weekday): string =
  case weekday
  of sunday: tr"Sunday"
  of monday: tr"Monday"
  of tuesday: tr"Tuesday"
  of wednesday: tr"Wednesday"
  of thursday: tr"Thursday"
  of friday: tr"Friday"
  of saturday: tr"Saturday"

func describeLong*(weekday: Weekday; date: Date): string =
  ## Such as `Wednesday 16th July 1997`.
  tr("{weekday} {day} {month} {year}", weekday = weekday.weekdayName, day = date.day.ordinalDay,
     month = date.month.monthName, year = date.year)

func describeMatchDay*(date: Date): string =
  ## When a match is, such as `Saturday 9th August`.
  tr("{weekday} {day} {month}", weekday = date.weekday.weekdayName, day = date.day.ordinalDay,
     month = date.month.monthName)
