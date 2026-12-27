## What the days bring to the players of people, against the original: injuries, bans, contracts,
## wishes and loans, with all their pages.

import std/[options, os]
import host/computer
import eventful_days, new_starts, pairs, player, suites

proc compareWithNewStarts(path: string; day: int) =
  ## The port's day has to be the same if it was interrupted on some of its pages.
  const pagesBetween = 30
  var pair = newDayPair(path, varyAll)
  for player in [pair.original, pair.port]: player.computer.memory.setDay(day)
  pair.begin(passDays, noRegisters, "the day")
  let snapshot = newFolder() / "snapshot"
  var pages = 0
  while true:
    inc pages
    if pages mod pagesBetween == 1 or pair.isAsked: pair.startAgain(snapshot)
    let control = pair.chooseControl(pages)
    pair.original.press(control)
    if pair.isOver(control): break
    pair.comparePages("page " & $pages)
  check pair.original.answer[].isSome
  pair.comparePlayers("after the last page")
  check pages > pagesBetween
  pair.close

suite "news about players":
  test "bring people the same news in January":
    compareDays(findState("1998-01"), 13 .. 19, varyAll)
  test "bring people the same news in July":
    compareDays(findState("1998-07"), 13 .. 19, varyAll)
  test "bring people the same news in June":
    compareDays(findState("1998-06"), 1 .. 5, varyAll)
  test "are the same after a new start in the middle of the news":
    compareWithNewStarts(findState("1998-01"), 13)
