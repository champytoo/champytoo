## The tables of clubs, against the original's.

import std/os
import host/[club_tables_bridge, computer, processor]
import original_saves/game_reader
import sim/games
import comparison, pairs, player, states, suites

const
  (previousControl, nextControl, firstClub) = (0, 1, 2)
  (form, crowds) = (0, 1)
  # The original's list of what it shows, which it makes anew each time.
  listOfOriginal: seq[Part] = @[(0x1EC7C8'u32, 127 * 6)]

proc readEverything(pair: Pair; competition, kind: int; where: string): int =
  ## Go to the last page and back again. Returns how many pages there are.
  result = 1
  pair.begin(clubTablesAt, {eax: competition, edx: kind}, where)
  if pair.original.controlNumbers.len == 1: # there is no table
    pair.press(doneControl, where & ", the end")
    return 0
  pair.press(previousControl, where & ", before the first page")
  while true:
    let before = pair.original.pictureChecksum
    pair.press(nextControl, where & ", after page " & $result)
    if pair.original.pictureChecksum == before: break
    inc result
  if result > 1: pair.press(previousControl, where & ", back")
  pair.press(doneControl, where & ", the end")

proc readAll(pair: Pair; month: string; step: int): seq[int] =
  ## The tables of every competition, or of each so many. Returns their lengths.
  let count = pair.original.computer.memory.readGame.competitions.len
  result = @[]
  for kind in [form, crowds]:
    for competition in countup(1, count - 1, step):
      result.add pair.readEverything(competition, kind, month & ", competition " & $competition &
                                     ", table " & $kind)

suite "the tables of clubs":
  test "show the form and the crowds of every competition":
    var pair = newPair(seasonFolder / "1998-03")
    pair.ignoresAnswers = true
    let lengths = pair.readAll("1998-03", step = 1)
    check 0 in lengths and 2 in lengths and 9 in lengths
    pair.compareEverything(listOfOriginal)

  test "know what the season has not brought yet, and who is human":
    for month in ["1997-08", "1997-09"]:
      var pair = newPair(seasonFolder / month)
      pair.ignoresAnswers = true
      discard pair.readAll(month, step = 9)
      pair.compareEverything(listOfOriginal)
    var pair = newPair(matchDay)
    pair.ignoresAnswers = true
    discard pair.readAll("match day", step = 6)
    pair.close

  test "lead to the pages of clubs":
    var pair = newPair(seasonFolder / "1998-03")
    pair.ignoresAnswers = true
    let premier = pair.original.computer.memory.readGame.famous[englishPremier]
    pair.begin(clubTablesAt, {eax: int(premier), edx: form}, "a table")
    pair.press(firstClub + 3, "the fourth club")
    pair.press(doneControl, "back to the table")
    pair.press(nextControl, "the second page")
    pair.press(firstClub, "a club there")
    pair.press(doneControl, "back to the second page")
    pair.press(doneControl, "the end")
    pair.compareEverything(listOfOriginal)
