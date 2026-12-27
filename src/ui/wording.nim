## Numbers, days and times in words.

import std/strutils
import ../sim/calendar
import months

const
  numbers = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
             "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen",
             "eighteen", "nineteen", "twenty"]
  ordinals = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth",
              "ninth", "tenth"]
  absences = [(2, "a couple of days"), (5, "a few days"), (9, "about a week"),
              (20, "a couple of weeks"), (25, "a few weeks"), (40, "about a month"),
              (55, "about six weeks"), (75, "a couple of months"), (105, "about three months"),
              (135, "about four months"), (165, "about five months"), (195, "about six months"),
              (225, "about seven months"), (255, "about eight months"), (285, "about nine months"),
              (315, "about ten months"), (345, "about eleven months"), (375, "about a year"),
              (495, "about fifteen months"), (585, "about eighteen months"),
              (675, "about twenty-one months")] ## up to so many days

func spell*(number: int): string =
  ## A number up to 99 in words.
  if number < numbers.len: numbers[number]
  else:
    const tens = ["twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
    tens[number div 10 - 2] & (if number mod 10 == 0: "" else: "-" & numbers[number mod 10])

func spellOrdinal*(number: int): string =
  ## A place up to the tenth in words.
  ordinals[number - 1]

func ordinal*(number: int; isWrongFrom111 = false): string =
  ## Such as `1st` and `12th`. The original wrote `111st`.
  let ending = if (if isWrongFrom111: number else: number mod 100) in 11 .. 13: "th"
               else:
                 case number mod 10
                 of 1: "st"
                 of 2: "nd"
                 of 3: "rd"
                 else: "th"
  $number & ending

func describeDay*(date: Date): string = date.day.ordinal & " " & shortMonthName(date.month)
  ## A day of the year, such as `5th Jan`.

func describeLongDay*(date: Date): string =
  ## A day of the year, such as `5th of January`.
  date.day.ordinal & " of " & monthNames[date.month - 1]

func describeMonth*(date: Date): string = monthNames[date.month - 1] & " " & $date.year
  ## Such as `January 1998`.

func shortDate*(date: Date): string =
  ## A date such as `5.1.98`.
  $date.day & "." & $date.month & "." & align($(date.year mod 100), 2, '0')

func describeAbsence*(days: int): string =
  ## About how long somebody will be out.
  for (most, text) in absences:
    if days <= most: return text
  "about two years"
