## The transfer market of the computer's clubs, in the place of the original's.

import std/options
import ../sim/[fixtures, games, market, random, squad_planning]
import computer, followed_game, live_fixtures, live_game, live_random, processor
import stand_ins

const
  planSquadAt* = 0x7E574'u32
  releasePlayerAt = 0x88528'u32

type LiveMarket* = ref object
  ## The market of the game in progress. It is open for the whole time, and only brought up to date.
  computer: Computer
  followed: FollowedGame
  market*: Market

proc newLiveMarket(computer: Computer): LiveMarket =
  LiveMarket(computer: computer, followed: computer.memory.followGame)

proc open(live: LiveMarket) =
  ## Everybody as they are now.
  let memory = live.computer.memory
  if live.market.game.clubs.len == memory.count(clubTable):
    live.followed.refresh(live.market.game)
    live.market.lookAgain
    return
  var game: Game
  live.followed.refresh(game)
  var towns: seq[string]
  for id in game.clubs.ids: towns.add memory.readTown(id)
  live.market = openMarket(game, towns, proc (date: Date; club: Option[ClubId]): seq[Fixture] =
    memory.readFixtures(date, club))

proc openLiveMarket*(computer: Computer): LiveMarket =
  ## The market now, for a look at it.
  result = computer.newLiveMarket
  result.open

func releaser(live: LiveMarket): ReleasePlayer =
  ## Lets the original release players, with all that it writes about it.
  let (computer, followed) = (live.computer, live.followed)
  result = proc (market: var Market; id: PlayerId; random: var Random) =
    {.cast(noSideEffect).}: # the rules see only that the market has changed
      followed.storeWishes(market.game)
      computer.memory.writeRandom(random)
      computer.call(releasePlayerAt, {eax: int(id), edx: int(market.game.freeTransfer.get)})
      followed.refresh(market.game)
      market.lookAgain
      random = computer.memory.readRandom

proc planSquads(live: LiveMarket) =
  live.computer.standInFor(planSquadAt, proc (computer: Computer; registers: Registers): int32 =
    let club = ClubId(registers.readShort(eax))
    var random = computer.memory.readRandom
    live.open
    live.market.planSquad(club, Plan(registers[edx] and 0xFF), live.releaser, random)
    live.followed.storeWishes(live.market.game)
    computer.memory.writeClub(club, live.market.club(club))
    computer.memory.writeRandom(random))

proc runMarket*(computer: Computer) =
  ## Take over the market from now on.
  computer.newLiveMarket.planSquads
