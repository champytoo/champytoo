## A date in words.

import ../sim/calendar
import months, wording

const weekdayNames: array[Weekday, string] = [
  "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

func describeLong*(weekday: Weekday; date: Date): string =
  ## Such as `Wednesday 16th July 1997`.
  weekdayNames[weekday] & " " & ordinal(date.day) & " " & monthNames[date.month - 1] & " " &
    $date.year

func describeMatchDay*(date: Date): string =
  ## When a match is, such as `Saturday 9th August`.
  weekdayNames[date.weekday] & " " & ordinal(date.day) & " " & monthNames[date.month - 1]
