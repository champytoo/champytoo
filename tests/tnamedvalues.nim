## From numbers to named values: in a file, by chance, and one after the other.
##
## Needs nothing of the original.

import std/options
import io/records
import sim/[calendar, lists, random]
import sim/matches/contests
import suites

suite "named values":
  test "the first one follows the last, also backwards":
    check sunday.after(6) == saturday
    check saturday.turned(1) == sunday
    check sunday.turned(-1) == saturday
    check false.turned(1) and not true.turned(1)

  test "a number that a file should not have is told":
    check 6.meaning(Weekday) == saturday
    check Weekday.numbered(-1).isNone and Weekday.numbered(7).isNone
    try:
      discard 7.meaning(Weekday)
      check false
    except StoredError as error: check error.msg == "there is no Weekday with the number 7"

  test "a ranking of nothing is empty":
    check rankBySwapping(@[]).len == 0
    check rankBySwapping(@[Natural(1), 3, 2]) == @[1, 2, 0]

  test "a choice by chance takes one number, and leaves nothing out":
    var random, alone = Random(state: 1)
    var (heights, fouls): (set[Height], set[Foul]) = ({}, {})
    for i in 1 .. 100:
      let height = random.pick(Height)
      check ord(height) == alone.below(3)
      heights.incl height
      let foul = random.pick(badFoul .. violence)
      check ord(foul) - ord(badFoul) == alone.below(2)
      fouls.incl foul
    check heights == {Height.low .. anyHeight} and fouls == {badFoul, violence}
