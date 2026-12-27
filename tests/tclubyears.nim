## What a new season brings the clubs, against the original's way.

import std/[options, os, random]
import host/[computer, guest_memory, layout, live_game, processor, stand_ins]
import sim/games
import eventful_days, new_starts, pairs, suites
from player import computer, newFolder, press

const
  endSeason = 0x46F38'u32
  (begun, clubsBegin) = (0x46F44'u32, 0x47FE5'u32) ## all before it is about players and managers
  planAllSquads = 0x48504'u32
  isCloseSeasonAt = 0xA44971'u32.listed
  priceLevelAt = 0x8BC5C8'u32.listed
  (crowdCountAt, crowdSumAt) = (0x3D1'u32, 0x3D2'u32)
  costsAt = 0x21B'u32 ## of a club
  tinyPart = 1e-12
  readOn = 99
  (fewPages, mostPages) = (5, 300)

proc prepare(player: player.Player) =
  ## Leave out what comes before, and the plans for the squads after it: `tseasonend` has them.
  player.computer.onReaching(begun, proc (computer: Computer) =
    computer.processor[eip] = clubsBegin.listed)
  player.computer.standInFor(planAllSquads, proc (computer: Computer; registers: Registers): int32 =
    0)

proc varyClubs(memory: GuestMemory; priceLevel: float) =
  ## Give clubs all sorts of names, money, grounds and crowds, and some of them people as managers.
  var random = initRand(7)
  memory.write(priceLevelAt, priceLevel)
  memory.write(isCloseSeasonAt, 0'u8)
  let game = memory.readGame
  for _ in 1 .. 4: discard memory.letPeopleLead(game, random)
  for id, original in game.clubs:
    var club = original
    if random.rand(1) == 0: club.reputation = random.rand(20)
    if random.rand(3) == 0: club.extraReputation = random.rand(-3 .. 3)
    club.whim = random.rand(255)
    club.ticketHolders = random.rand(1000)
    if random.rand(1) == 0: club.cash = random.rand(-1e6 .. 3e7)
    if random.rand(2) == 0: club.capacity = random.rand(1000 .. 90000)
    if random.rand(2) == 0: club.following = random.rand(60)
    if random.rand(2) == 0 and club.division.isSome:
      club.lastDivision = some(CompetitionId(int(club.division.get) + random.rand(-1 .. 1)))
    memory.writeClub(id, club)
    let record = clubTable.start.listed + Address(int(id) * clubTable.size)
    let matches = random.rand(30)
    memory.write(record + crowdCountAt, uint8(matches))
    let crowd = club.capacity * random.rand(80 .. 100) div 100
    memory.write(record + crowdSumAt, int32(matches * crowd))

proc newYears(path: string; priceLevel: float): Pair =
  result = newPair(path, proc (memory: GuestMemory) = memory.varyClubs(priceLevel))
  result.ignoresAnswers = true
  for player in [result.original, result.port]: player.prepare

proc settleCosts(pair: Pair) =
  ## The original computes with more digits, so the last ones of what a ground costs may differ. No
  ## page shows them.
  let (memory, other) = (pair.original.computer.memory, pair.port.computer.memory)
  for number in 0 ..< memory.count(clubTable):
    let place = clubTable.start.listed + Address(number * clubTable.size) + costsAt
    let (cost, found) = (memory.read(place, float64), other.read(place, float64))
    if abs(cost - found) <= tinyPart * abs(cost): other.write(place, cost)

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
  pair.settleCosts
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
