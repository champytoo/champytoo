## What the end of a season does to the managers, against the original's way: who becomes known, who
## retires, and who comes then.

import std/[options, os, random]
import host/[computer, guest_memory, layout, live_game, processor]
import sim/games
import eventful_days, match_days, new_starts, pairs, suites
from player import computer, newFolder, press

const
  endSeason = 0x46F38'u32
  (begun, managersBegin) = (0x46F44'u32, 0x47E55'u32) ## all before it is about players
  (managersDone, leave) = (0x47FE5'u32, 0x484F5'u32)
  seasonsBegunAt = 0xA44978'u32.listed
  readOn = 99
  mostPages = 300

proc prepare(player: player.Player) =
  ## Leave out what comes before and after.
  player.stopTime
  player.computer.onReaching(begun, proc (computer: Computer) =
    computer.processor[eip] = managersBegin.listed)
  player.computer.onReaching(managersDone, proc (computer: Computer) =
    computer.processor[eip] = leave.listed)

proc varyManagers(memory: GuestMemory; seasonsBegun: int) =
  ## Let them have any success and age, but only some be old. A few lead a country, or did play.
  const oldAge = 45
  var random = initRand(5)
  memory.write(seasonsBegunAt, uint8(seasonsBegun))
  for id, original in memory.readGame.managers:
    var manager = original
    manager.points = random.rand(250_000)
    manager.reputation = random.rand(1 .. 200)
    manager.yearsInGame = if random.rand(9) == 0: random.rand(oldAge) else: random.rand(9)
    if manager.human.isNone and random.rand(9) == 0: manager.hasRetired = true
    memory.writeManager(id, manager)

proc newYears(path: string; seasonsBegun: int): Pair =
  result = newPair(path, proc (memory: GuestMemory) = memory.varyManagers(seasonsBegun))
  result.ignoresAnswers = true
  for player in [result.original, result.port]: player.prepare

proc compareYears(path: string; seasonsBegun: int) =
  let pair = newYears(path, seasonsBegun)
  var answer = pair.begin(endSeason, noRegisters, "the end of the season")
  var pages = 0
  while answer.isNone and pages < mostPages:
    inc pages
    answer = pair.press(readOn, "page " & $pages)
  check answer.isSome
  check pages > 1
  pair.settleMouse
  pair.compareEverything

proc compareWithNewStarts(path: string) =
  ## The same, but the port is interrupted on each page.
  var pair = newYears(path, seasonsBegun = 1)
  let snapshot = newFolder() / "snapshot"
  pair.begin(endSeason, noRegisters, "the end of the season")
  var pages = 0
  while true:
    inc pages
    pair.startAgain(snapshot)
    pair.port.prepare
    pair.original.press(readOn)
    if pair.isOver(readOn): break
    pair.comparePages("page " & $pages)
  check pair.original.answer[].isSome
  check pages > 1
  pair.compareGames
  pair.close

suite "the end of a season for the managers":
  test "is the original's": compareYears(findState("1998-06"), seasonsBegun = 3)
  test "is the original's after the first season":
    compareYears(findState("1997-11"), seasonsBegun = 1)
  test "is the same after new starts on each page": compareWithNewStarts(findState("1998-06"))
