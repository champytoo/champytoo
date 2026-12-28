## What a new season brings the clubs, against the original's way.

import std/[options, os]
import host/[computer, processor, stand_ins]
import original_saves/[guest_memory, layout]
import sim/games
import eventful_days, new_starts, pairs, season_ends, suites
from player import computer, newFolder, press

const
  endSeason = 0x46F38'u32
  (begun, clubsBegin) = (0x46F44'u32, 0x47FE5'u32) ## all before it is about players and managers
  planAllSquads = 0x48504'u32
  costsAt = 0x21B'u32 ## of a club
  readOn = 99
  (fewPages, mostPages) = (5, 300)

proc prepare(player: player.Player) =
  ## Leave out what comes before, and the plans for the squads after it: `tseasonend` has them.
  player.computer.onReaching(begun, proc (computer: Computer) =
    computer.processor[eip] = clubsBegin.listed)
  player.computer.standInFor(planAllSquads, proc (computer: Computer; registers: Registers): int32 =
    0)

proc newYears(path: string; priceLevel: float): Pair =
  result = newPair(path, proc (memory: GuestMemory) = memory.varyClubs(priceLevel))
  result.ignoresAnswers = true
  for player in [result.original, result.port]: player.prepare

proc compareYears(path: string; priceLevel: float) =
  let pair = newYears(path, priceLevel)
  var answer = pair.begin(endSeason, noRegisters, "the new season")
  var pages = 0
  while answer.isNone and pages < mostPages:
    inc pages
    answer = pair.press(readOn, "page " & $pages)
  check answer.isSome
  check pages > fewPages
  pair.settleMouse
  pair.compareEverything

proc compareWithNewStarts(path: string) =
  ## The same, but the port is interrupted on each page.
  var pair = newYears(path, 1.0)
  let snapshot = newFolder() / "snapshot"
  pair.begin(endSeason, noRegisters, "the new season")
  var pages = 0
  while true:
    inc pages
    pair.startAgain(snapshot)
    pair.port.prepare
    pair.original.press(readOn)
    if pair.isOver(readOn): break
    pair.comparePages("page " & $pages)
  check pair.original.answer[].isSome
  check pages > fewPages
  pair.compareGames
  pair.close

suite "what a new season brings the clubs":
  test "is the original's":
    compareYears(findState("1998-06"), 1.0)
  test "is the original's when everything is dearer":
    compareYears(findState("1997-11"), 1.37)
  test "is the same after new starts on each page":
    compareWithNewStarts(findState("1998-06"))
