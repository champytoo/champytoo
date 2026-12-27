## The transfer market of the computer's clubs, in the place of the original's.

import std/options
import ../io/texts
import ../sim/[fixtures, games, market, moves, planning_order, random, shopping,
               squad_planning, teams]
import ../ui/display
import computer, followed_game, guest_memory, layout, live_books, live_deals, live_fixtures,
    live_game, live_random, messages, processor, stand_ins

const
  planSquadAt* = 0x7E574'u32
  planAllSquadsAt* = 0x48504'u32 ## near the end of a season
  goShoppingAt* = 0x7BB28'u32 ## for a day. It first tells people of deadlines
  (shoppingAt, shoppingDoneAt) = (0x7BE11'u32, 0x7C57D'u32) ## the rest of it
  hasPlannedAt = 0x32'u32 ## of a club
  transferAt* = 0x86FE0'u32
  releaseAt* = 0x88528'u32
  lendAt* = 0x8827C'u32
  endLoanAt* = 0x88454'u32
  clubsPerPage = 20 ## A page about who is busy takes longer than a club does.
  notTold = -1 ## in place of whether a tribunal set the fee
  managerToo = -1 ## in place of the number of players in exchange
  answerBidAt = 0x88884'u32 ## for a computer's club, and tell the people whom it concerns
  askHumanAt = 0x89200'u32

type LiveMarket* = ref object
  ## The market of the game in progress. It is open for the whole time, and only brought up to date.
  computer: Computer
  followed: FollowedGame
  market*: Market
  books: Books
  movedPlayers: seq[PlayerId] ## since the market was last stored
  changedClubs: seq[ClubId]

proc store(live: LiveMarket; market: var Market; random: Random) =
  ## Let the original know what has changed.
  let memory = live.computer.memory
  live.followed.storeWishes(market.game)
  for id in live.movedPlayers: memory.writePlayer(id, market.game.players[id])
  for id in live.changedClubs: memory.writeClub(id, market.game.clubs[id])
  if live.movedPlayers.len > 0: memory.writeDearestTransfer(market.game.dearestTransfer)
  memory.writeDeals(market.deals)
  live.computer.memory.writeRandom(random)

proc watch(live: LiveMarket): Books =
  ## The books, which tell also who has moved.
  result = live.computer.openBooks
  let books = result
  result.openCareer = proc (market: var Market; id: PlayerId) =
    let player = market.player(id)
    {.cast(noSideEffect).}:
      live.movedPlayers.add id
      for club in [player.club, player.loanClub]:
        if club.isSome: live.changedClubs.add club.get
    books.openCareer(market, id)
  result.noteTeam = proc (market: var Market; id: PlayerId; team: ClubId;
                          arrival: Option[Arrival]) =
    {.cast(noSideEffect).}:
      live.changedClubs.add team
      if market.club(team).nation.isSome: live.changedClubs.add market.club(team).nation.get
    books.noteTeam(market, id, team, arrival)
  result.tell = proc (market: var Market; news: MoveNews; random: var Random) =
    # Whatever a page may read has to be as the rules have left it.
    {.cast(noSideEffect).}: live.store(market, random)
    books.tell(market, news, random)

proc newLiveMarket(computer: Computer): LiveMarket =
  result = LiveMarket(computer: computer, followed: computer.memory.followGame)
  result.books = result.watch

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
  ## What the original still does: let people answer bids, or tell them about the answers.
  template doOutside(listing: Address; registers: untyped) =
    {.cast(noSideEffect).}: # the rules see only that the market has changed
      live.callOriginal(market, random, listing, registers)
  result.release = live.books.releaser
  result.decide = proc (market {.inject.}: var Market; place: BidPlace;
                        random {.inject.}: var Random) =
    let seller = market.player(market.deals[place.deal].player).club.get
    let isAsked = market[seller].isLedByHuman or market.game.isReservesOfHuman(seller)
    doOutside((if isAsked: askHumanAt else: answerBidAt),
              {eax: place.deal, edx: place.bid, ebx: ord(newBid)})

proc change(live: LiveMarket; rule: proc (market: var Market; random: var Random) {.gcsafe.}) =
  ## Let a rule change the market.
  var random = live.computer.memory.readRandom
  let (movedBefore, changedBefore) = (live.movedPlayers, live.changedClubs)
  live.open
  live.market.rule(random)
  live.store(live.market, random)
  # If another rule is in the middle of its work, it still has to store its own.
  live.movedPlayers = movedBefore
  live.changedClubs = changedBefore

proc planSquads(live: LiveMarket) =
  live.computer.standInFor(planSquadAt, proc (computer: Computer; registers: Registers): int32 =
    let (club, plan) = (ClubId(registers.readShort(eax)), Plan(registers[edx] and 0xFF))
    live.change(proc (market: var Market; random: var Random) =
      market.planSquad(club, plan, live.outsideOf.release, random)))

proc planAllSquads(live: LiveMarket) =
  ## Let the clubs think about whom to sell, and then about whom to buy. The most attractive ones
  ## come first, and what they plan can change the others.
  let (computer, memory) = (live.computer, live.computer.memory)
  var hasPlanned: seq[bool]
  for plan in whomToSell .. whomToBuy:
    var planned = 0
    hasPlanned = newSeq[bool](memory.countClubs)
    live.change(proc (market: var Market; random: var Random) =
      while (let club = market.nextToPlan(hasPlanned); club.isSome):
        if plan == whomToBuy and planned mod clubsPerPage == 0:
          computer.showBusy(Message(team: club.get, title: "Shortlisting"))
        inc planned
        market.planSquad(club.get, plan, live.outsideOf.release, random)
        hasPlanned[int(club.get)] = true)
  for number, has in hasPlanned:
    memory.write(ClubId(number).placeOf.address + hasPlannedAt, int16(has))

proc shopAround(live: LiveMarket) =
  live.computer.standInForPart(shoppingAt, shoppingDoneAt, proc (computer: Computer) =
    live.change(proc (market: var Market; random: var Random) =
      market.shopAround(live.outsideOf, random)))

proc readMove(computer: Computer; registers: Registers; market: Market): Move =
  ## Who goes where, and for what.
  let memory = computer.memory
  let stack = computer.processor[esp]
  let tribunal = memory.read(stack + 12, int8)
  let exchanges = memory.read(stack + 16, int8)
  result = Move(player: PlayerId(registers.readShort(eax)),
                newClub: ClubId(registers.readShort(edx)),
                kind: TransferKind(registers[ebx] and 0xFF), contract: memory.readSignedContract,
                fee: memory.read(stack + 4, float64), isByTribunal: tribunal > 0,
                exchanges: max(0, int(exchanges)), becomesManager: exchanges == managerToo,
                isSecret: tribunal == notTold)
  if result.isSecret: return
  result.rejected = memory.readText(memory.read(stack + 28, Address)).decode
  if exchanges > 0:
    let deal = market.deals[memory.read(stack + 20, int16)]
    for exchange in deal.bids[memory.read(stack + 24, int8)].exchanges:
      result.exchanged.add exchange.player

proc movePlayers(live: LiveMarket) =
  ## Let players change clubs, for good or on loan.
  template takeOver(listing: Address; count: int; action: untyped) =
    live.computer.standInFor(listing, stackArguments = count,
                             standIn = proc (computer {.inject.}: Computer;
                                             registers {.inject.}: Registers): int32 =
      let (player {.inject.}, club {.inject.}) = (PlayerId(registers.readShort(eax)),
                                                  ClubId(registers.readShort(edx)))
      live.change(proc (market {.inject.}: var Market; random {.inject.}: var Random) = action))
  takeOver(transferAt, 7):
    market.transfer(computer.readMove(registers, market), live.books, random)
  takeOver(releaseAt, 0): market.release(player, club, live.books)
  takeOver(lendAt, 0): market.lend(player, club, live.books, random)
  takeOver(endLoanAt, 0): market.endLoan(player, live.books)

proc runMarket*(computer: Computer; marksExchanges: bool) =
  ## Take over the market from now on. `marksExchanges` keeps a bug, see `Books`.
  let live = computer.newLiveMarket
  live.books.marksExchanges = marksExchanges
  live.planSquads
  live.computer.standInFor(planAllSquadsAt, proc (computer: Computer;
                                                  registers: Registers): int32 =
    live.planAllSquads)
  live.shopAround
  live.movePlayers
