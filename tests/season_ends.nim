## Clubs and managers to whom a lot happens at the end of a season.

import std/[options, random]
import host/live_game
import original_saves/[addresses, original_memory]
import sim/games
import eventful_days

const
  isCloseSeasonAt = 0xA44971'u32.listed
  priceLevelAt = 0x8BC5C8'u32.listed
  (crowdCountAt, crowdSumAt) = (0x3D1'u32, 0x3D2'u32)
  seasonsBegunAt = 0xA44978'u32.listed

proc varyClubs*(memory: OriginalMemory; priceLevel: float) =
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

proc varyManagers*(memory: OriginalMemory; seasonsBegun: int) =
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
