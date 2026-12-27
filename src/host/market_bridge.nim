## The transfer market of the computer's clubs, in the place of the original's.

import std/options
import ../sim/[fixtures, games, market, random, shopping, squad_planning, teams]
import computer, followed_game, layout, live_deals, live_fixtures, live_game, live_random
import processor, stand_ins

const
  planSquadAt* = 0x7E574'u32
  goShoppingAt* = 0x7BB28'u32 ## for a day. It first tells people of deadlines
  (shoppingAt, shoppingDoneAt) = (0x7BE11'u32, 0x7C57D'u32) ## the rest of it
  releasePlayerAt = 0x88528'u32
  answerBidAt = 0x88884'u32 ## for a computer's club, and tell the people whom it concerns
  askHumanAt = 0x89200'u32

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
    live.market.deals = memory.readDeals
    live.market.lookAgain
    return
  var game: Game
  live.followed.refresh(game)
  var towns: seq[string]
  for id in game.clubs.ids: towns.add memory.readTown(id)
  live.market = openMarket(game, towns, proc (date: Date; club: Option[ClubId]): seq[Fixture] =
    memory.readFixtures(date, club))
  live.market.deals = memory.readDeals

proc openLiveMarket*(computer: Computer): LiveMarket =
  ## The market now, for a look at it.
  result = computer.newLiveMarket
  result.open

proc store(live: LiveMarket; market: var Market; random: Random) =
  ## Let the original know what has changed.
  live.followed.storeWishes(market.game)
  live.computer.memory.writeDeals(market.deals)
  live.computer.memory.writeRandom(random)

proc callOriginal(live: LiveMarket; market: var Market; random: var Random; listing: Address;
                  registers: openArray[(Register, int)]) =
  ## Let the original do something in the middle of the port's rules.
  live.store(market, random)
  live.computer.call(listing, registers)
  live.followed.refresh(market.game)
  market.deals = live.computer.memory.readDeals
  market.lookAgain
  random = live.computer.memory.readRandom

func outsideOf(live: LiveMarket): Outside =
  ## What the original still does: release players, with all that it writes about it, and let people
  ## answer bids, or tell them about the answers.
  template doOutside(listing: Address; registers: untyped) =
    {.cast(noSideEffect).}: # the rules see only that the market has changed
      live.callOriginal(market, random, listing, registers)
  result.release = proc (market {.inject.}: var Market; id: PlayerId;
                         random {.inject.}: var Random) =
    doOutside(releasePlayerAt, {eax: int(id), edx: int(market.game.freeTransfer.get)})
  result.decide = proc (market {.inject.}: var Market; place: BidPlace;
                        random {.inject.}: var Random) =
    let seller = market.player(market.deals[place.deal].player).club.get
    let isAsked = market[seller].isLedByHuman or market.game.isReservesOfHuman(seller)
    doOutside((if isAsked: askHumanAt else: answerBidAt),
              {eax: place.deal, edx: place.bid, ebx: ord(newBid)})

proc change(live: LiveMarket; rule: proc (market: var Market; random: var Random) {.gcsafe.}) =
  ## Let a rule change the market.
  var random = live.computer.memory.readRandom
  live.open
  live.market.rule(random)
  live.store(live.market, random)

proc planSquads(live: LiveMarket) =
  live.computer.standInFor(planSquadAt, proc (computer: Computer; registers: Registers): int32 =
    let (club, plan) = (ClubId(registers.readShort(eax)), Plan(registers[edx] and 0xFF))
    live.change(proc (market: var Market; random: var Random) =
      market.planSquad(club, plan, live.outsideOf.release, random)))

proc shopAround(live: LiveMarket) =
  live.computer.standInForPart(shoppingAt, shoppingDoneAt, proc (computer: Computer) =
    live.change(proc (market: var Market; random: var Random) =
      market.shopAround(live.outsideOf, random)))

proc runMarket*(computer: Computer) =
  ## Take over the market from now on.
  let live = computer.newLiveMarket
  live.planSquads
  live.shopAround
