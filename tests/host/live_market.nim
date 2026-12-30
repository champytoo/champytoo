## The transfer market in the place of the original's, kept up to date for ChampyToo's rules.

import std/[options, sequtils, strutils]
import addresses, computer, live_competitions, live_game, page_display, partial_game, processor,
       slots
import io/[club_layouts, layouts, records, texts]
import original_saves/[fixture_reader, game_reader, original_memory]
import play/days/club_days
import sim/[games, random]
import sim/competitions/fixtures
import sim/managers/career_notes
import sim/players/careers
import sim/transfers/[market, moves, shopping, squad_planning, transfers]
import ui/[display, player_news]
from io/bytes import firstYear

# --- Careers bridge ---
# The careers of players: where the original has one in memory, and how it is kept up to date.

func open(memory: OriginalMemory; number: int; isWriting: bool): Record =
  let start = careerAt + uint32(number * seasonSize)
  openRecord(memory.place(start, seasonSize), seasonSize, isWriting)

func readSeasonYear(memory: OriginalMemory): int = firstYear + int(memory.read(seasonAt, uint8))

func readCareer(memory: OriginalMemory): Career =
  ## The career in memory. Behind its end all is 0, but a season can be without a year.
  result = @[]
  for number in 0 ..< mostSeasons:
    let season = memory.readBytes(careerAt + uint32(number * seasonSize), seasonSize)
    if season.allIt(it == '\0'): return
    result.add CareerSeason()
    memory.open(number, isWriting = false).exchange(result[^1])

proc writeCareer(memory: OriginalMemory; career: Career) =
  for number, season in career:
    var fields = season
    memory.open(number, isWriting = true).exchange(fields)

proc noteSeason*(computer: Computer; id: PlayerId; arrival = none(Arrival)) =
  ## Write down what a player has done this season so far, in the career that is in memory. With
  ## `arrival` it goes on at another club.
  let memory = computer.memory
  var game: Game
  memory.readFacts(game)
  var player: Player
  memory.refresh(id, player)
  let team = if player.isOnLoan: player.loanClub else: player.club
  var club: Club
  memory.refresh(team.get, club)
  if team.get in game.standIns or club.continent == some(defunct): return
  var career = memory.readCareer
  career.noteSeason(player, memory.readSeasonYear, arrival)
  career.setLen(min(career.len, mostSeasons))
  memory.writeCareer(career)

proc countSeason*(memory: OriginalMemory; id: PlayerId; team: ClubId) =
  ## Let the season of a player be that for one club, by the career that is in memory.
  var player: Player
  memory.refresh(id, player)
  player.season = memory.readCareer.sumSeason(memory.readSeasonYear, [team])
  memory.writePlayer(id, player)

proc openCareer*(computer: Computer; player: PlayerId) =
  ## Get the career of a player into memory, with this season so far.
  computer.call(loadCareerAt, {eax: computer.memory.readSlot, edx: int(player)})
  computer.noteSeason(player)

proc readCareer*(computer: Computer; player: PlayerId): Career =
  ## The career of a player, with this season so far.
  computer.openCareer(player)
  computer.memory.readCareer

func readArrival(computer: Computer; registers: Registers): Option[Arrival] =
  ## How the player came to his club, if that is what is new: `edx` tells whether it is, and `ebx`
  ## the kind; the fee and two flags are on the stack.
  if uint8(registers[edx] and 0xFF) == 0: return
  let stack = computer.processor[esp]
  var arrival = Arrival(kind: registers.readByte(ebx).meaning(TransferKind),
                        fee: computer.memory.read(stack + 4, float64),
                        exchanges: int(computer.memory.read(stack + 16, int8)))
  openRecord(computer.memory.place(stack + 12, 1), 1, isWriting = false)
    .exchangeFeeOrigin(0, arrival)
  some(arrival)

proc noteSeasons*(computer: Computer) =
  ## Take over how a season is written down.
  computer.standInFor(noteSeasonAt, stackArguments = 4,
                      standIn = proc (computer: Computer; registers: Registers) =
    computer.noteSeason(PlayerId(registers.readShort(eax)), computer.readArrival(registers)))

# --- Live books ---
# What the original still writes down when a player moves: his career, those of managers and the
# list of transfers.

const
  eligibilitiesAt = 0x8D'u32 ## in a player's record

func readEligibilities(memory: OriginalMemory; id: PlayerId): Eligibilities =
  result = default(Eligibilities)
  for i in 0 ..< mostInOriginal:
    let place = id.placeOf.address + eligibilitiesAt + Address(i)
    result[i] = memory.read(place, uint8).meaning(Eligibility)

proc writeEligibilities(memory: OriginalMemory; id: PlayerId; own: Eligibilities) =
  for i in 0 ..< mostInOriginal:
    memory.write(id.placeOf.address + eligibilitiesAt + Address(i), uint8(ord(own[i])))

func readSignedContract*(memory: OriginalMemory): Contract =
  ## The contract that a player signs now.
  openRecord(memory.place(contractAt, contractSize), contractSize, isWriting = false)
    .exchange(result)

proc noteTeam(computer: Computer; market: var Market; id: PlayerId; team: ClubId;
              arrival: Option[Arrival]) =
  let memory = computer.memory
  memory.writePlayer(id, market.game.players[id])
  computer.noteSeason(id, arrival)
  memory.countSeason(id, team)
  memory.refresh(id, market.game.players[id])

proc readNames(computer: Computer; id: PlayerId): PlayerNames =
  let (first, family) = computer.findNameNumbers(id)
  (int(first), int(family))

proc findCups(computer: Computer; market: Market; club: ClubId): EuropeanCups =
  result = {}
  for number in 0 .. high(Eligibilities):
    let cup = CompetitionId(number)
    if number < market.game.competitions.len and
        market.game.competitions[cup].kind == european and
        computer.memory.isInRound(club, cup):
      result.incl number

proc tellManager(computer: Computer; transfer: Transfer; names: PlayerNames; club, other: ClubId;
                 event: CareerEvent) =
  computer.noteInCareer(club, event, float(names.first), float(names.second), float(other),
                        float(ord(transfer.kind)), transfer.fee,
                        float(ord(transfer.isByTribunal)), float(transfer.exchanges))

proc tellManagers(computer: Computer; market: Market; transfer: Transfer; names: PlayerNames;
                  directions: set[Direction]) =
  let (oldClub, newClub) = (transfer.oldClub, transfer.newClub)
  if playersOut in directions and market.club(oldClub).manager.isSome:
    computer.tellManager(transfer, names, oldClub, newClub, soldPlayer)
  if playersIn in directions and market.club(newClub).manager.isSome:
    computer.tellManager(transfer, names, newClub, oldClub, signedPlayer)

func openBooks*(computer: Computer): Books =
  ## All of it. The rules see only that the market changes.
  template quietly(action: untyped) =
    {.cast(noSideEffect).}: action
  let memory = computer.memory
  Books(
    openCareer: proc (market: var Market; id: PlayerId) = quietly: computer.openCareer(id),
    noteTeam: proc (market: var Market; id: PlayerId; team: ClubId; arrival: Option[Arrival]) =
      quietly: computer.noteTeam(market, id, team, arrival),
    closeCareer: proc (id: PlayerId) =
      quietly: discard computer.call(saveCareerAt, {eax: memory.readSlot, edx: int(id)}),
    readNames: proc (market: Market; id: PlayerId): PlayerNames =
      quietly: result = computer.readNames(id),
    findCups: proc (market: Market; club: ClubId): EuropeanCups =
      quietly: result = computer.findCups(market, club),
    readEligibilities: proc (id: PlayerId): Eligibilities =
      memory.readEligibilities(id),
    storeEligibilities: proc (id: PlayerId; own: Eligibilities) =
      quietly: memory.writeEligibilities(id, own),
    listTransfer: proc (market: Market; transfer: Transfer) =
      quietly: memory.addTransfer(transfer, market.game.weekday),
    tellManagers: proc (market: Market; transfer: Transfer; names: PlayerNames;
                        directions: set[Direction]) =
      quietly: computer.tellManagers(market, transfer, names, directions),
    tell: proc (market: var Market; news: MoveNews; random: var Random) =
      quietly:
        memory.writeRandom(random)
        computer.showMessage(memory.readGame.describeMove(news))
        random = memory.readRandom)

# --- Live market ---
# The transfer market, kept up to date for ChampyToo's rules, which ask and change it all day long.

const
  neverSeen = -1

type LiveMarket* = ref object
  ## The market of the game in progress. It is open for the whole time, and only brought up to date.
  computer*: Computer
  followed: FollowedGame
  seenAt: int ## the turn of the computer when the market was last looked at
  market*: Market
  books*: Books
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

proc followMarket*(computer: Computer): LiveMarket =
  ## A market that nobody has looked at yet. Its books know it, so it never leaves memory: take one
  ## for the whole game, not one for each page.
  result = LiveMarket(computer: computer, followed: computer.memory.followGame)
  result.books = result.watch

proc open*(live: LiveMarket) =
  ## Everybody as they are now. That takes no time if the program did nothing since the last look.
  let (memory, turn) = (live.computer.memory, live.computer.turns)
  if live.market.game.clubs.len != memory.count(clubTable):
    var game: Game
    live.followed.refresh(game)
    live.market = openMarket(game, proc (date: Date; club: Option[ClubId]): seq[Fixture] =
      memory.readFixtures(date, club), kept = allBugs)
  elif live.seenAt != turn:
    live.followed.refresh(live.market.game)
    live.market.lookAgain
  live.market.deals = memory.readDeals
  live.seenAt = turn

proc lookAgain*(live: LiveMarket) =
  ## ChampyToo has changed something in the game's memory without the program.
  live.seenAt = neverSeen

proc openLiveMarket*(computer: Computer): LiveMarket =
  ## The market now, for a look at it.
  result = computer.followMarket
  result.open

proc callOriginal(live: LiveMarket; market: var Market; random: var Random; listing: Address;
                  registers: openArray[(Register, int)]) =
  ## Let the original do something in the middle of ChampyToo's rules.
  live.store(market, random)
  live.computer.call(listing, registers)
  live.open
  random = live.computer.memory.readRandom

func outside*(live: LiveMarket): Outside =
  ## What the original still does: let people answer bids, or tell them about the answers.
  template doOutside(listing: Address; registers: untyped) =
    {.cast(noSideEffect).}: # the rules see only that the market has changed
      live.callOriginal(market, random, listing, registers)
  result.release = live.books.releaser
  result.decide = proc (market {.inject.}: var Market; place: BidPlace;
                        random {.inject.}: var Random) =
    doOutside((if market.game.isForPerson(market.deals[place.deal]): askHumanAt else: answerBidAt),
              {eax: place.deal, edx: place.bid, ebx: ord(newBid)})

template ask*(live: LiveMarket; question: untyped): untyped =
  ## The answer of a rule that only looks at the `market`, but may draw from `random`.
  block:
    live.open
    template market: untyped {.inject, used.} = live.market
    var random {.inject, used.} = live.computer.memory.readRandom
    let answer = question
    live.computer.memory.writeRandom(random)
    answer

proc change*(live: LiveMarket; rule: proc (market: var Market; random: var Random) {.gcsafe.}) =
  ## Let a rule change the market.
  var random = live.computer.memory.readRandom
  let (movedBefore, changedBefore) = (live.movedPlayers, live.changedClubs)
  live.open
  live.market.rule(random)
  live.store(live.market, random)
  # If another rule is in the middle of its work, it still has to store its own.
  live.movedPlayers = movedBefore
  live.changedClubs = changedBefore

# --- Live moves ---
# Players who sign, come or go because of something that is no deal between clubs: a new manager
# who still plays, a career that ends, a contract that is over.
#
# Other parts of ChampyToo ask for this in the middle of their own work, and may have changed the
# game's memory just before. So everybody is looked at again each time.

proc changeNow(live: LiveMarket;
               rule: proc (market: var Market; random: var Random) {.gcsafe.}) =
  live.lookAgain
  live.change(rule)

proc release*(live: LiveMarket; player: PlayerId; wayOut: ClubId) =
  ## Let him go to one of the places for those without a club.
  live.changeNow(proc (market: var Market; random: var Random) =
    market.release(player, wayOut, live.books))

proc endLoan*(live: LiveMarket; player: PlayerId) =
  live.changeNow(proc (market: var Market; random: var Random) =
    market.endLoan(player, live.books))

proc moveToReserves*(live: LiveMarket; player: PlayerId) =
  live.changeNow(proc (market: var Market; random: var Random) =
    market.moveToReserves(player, live.books, random))

proc bringAlong*(live: LiveMarket; player: PlayerId; club: ClubId) =
  ## Let a new manager who still plays come to his club as a player too.
  live.changeNow(proc (market: var Market; random: var Random) =
    market.bringAlong(player, club, live.books, random))

proc changeMorale*(live: LiveMarket; player: PlayerId; change: int) =
  live.changeNow(proc (market: var Market; random: var Random) =
    market.changeMorale(player, change, random))

# --- Market bridge ---
# The transfer market of the computer's clubs, in the place of the original's.

const
  planSquadAt* = 0x7E574'u32
  (shoppingAt, shoppingDoneAt) = (0x7BE11'u32, 0x7C57D'u32)
    ## The part of `goShoppingAt` after people were told of deadlines.
  hasPlannedAt = 0x32'u32 ## of a club
  notTold = -1 ## in place of whether a tribunal set the fee
  managerToo = -1 ## in place of the number of players in exchange

proc planSquads(live: LiveMarket) =
  live.computer.standInFor(planSquadAt, proc (computer: Computer; registers: Registers) =
    let (club, plan) = (ClubId(registers.readShort(eax)), registers.readByte(edx).meaning(Plan))
    live.change(proc (market: var Market; random: var Random) =
      market.planSquad(club, plan, live.outside.release, random)))

proc planAllSquads*(live: LiveMarket) =
  ## Let all clubs think about whom to sell and whom to buy.
  let (computer, memory) = (live.computer, live.computer.memory)
  live.lookAgain
  var hasPlanned: seq[bool]
  var planned = 0
  proc tellWhoIsBusy(club: ClubId) =
    if planned mod clubsPerPage == 0: computer.showBusy(tellPlanning(club))
    inc planned
  live.change(proc (market: var Market; random: var Random) =
    hasPlanned = market.planAllSquads(live.outside.release, random, tellWhoIsBusy))
  for number, has in hasPlanned:
    memory.write(ClubId(number).placeOf.address + hasPlannedAt, int16(has))

proc shopAround(live: LiveMarket) =
  live.computer.standInForPart(shoppingAt, shoppingDoneAt, proc (computer: Computer) =
    live.change(proc (market: var Market; random: var Random) =
      market.shopAround(live.outside, random)))

proc readMove(computer: Computer; registers: Registers; market: Market): Move =
  ## Who goes where, and for what. On the stack are the fee, whether a tribunal set it, the number
  ## of exchanges, the deal and its bid, and the names of the clubs that were rejected.
  let memory = computer.memory
  let stack = computer.processor[esp]
  let tribunal = memory.read(stack + 12, int8)
  let exchanges = memory.read(stack + 16, int8)
  result = Move(player: PlayerId(registers.readShort(eax)),
                newClub: ClubId(registers.readShort(edx)),
                kind: registers.readByte(ebx).meaning(TransferKind),
                contract: memory.readSignedContract, fee: memory.read(stack + 4, float64),
                isByTribunal: tribunal > 0,
                exchanges: max(0, int(exchanges)), becomesManager: exchanges == managerToo,
                isSecret: tribunal == notTold)
  if result.isSecret: return
  let rejected = memory.readText(memory.read(stack + 28, Address)).decode # as `A, B and C`
  if rejected != "":
    let parts = rejected.rsplit(" and ", maxsplit = 1)
    result.rejected = parts[0].split(", ") & parts[1 .. ^1]
  if exchanges > 0:
    let deal = market.deals[memory.read(stack + 20, int16)]
    for exchange in deal.bids[memory.read(stack + 24, int8)].exchanges:
      result.exchanged.add exchange.player

proc movePlayers(live: LiveMarket) =
  ## Let players change clubs, for good or on loan.
  template takeOver(listing: Address; count: int; action: untyped) =
    live.computer.standInFor(listing, stackArguments = count,
                             standIn = proc (computer {.inject.}: Computer;
                                             registers {.inject.}: Registers) =
      let (player {.inject, used.}, club {.inject, used.}) = (PlayerId(registers.readShort(eax)),
                                                              ClubId(registers.readShort(edx)))
      live.change(proc (market {.inject.}: var Market; random {.inject.}: var Random) = action))
  takeOver(transferAt, 7):
    market.transfer(computer.readMove(registers, market), live.books, random)
  takeOver(releaseAt, 0): market.release(player, club, live.books)
  takeOver(lendAt, 0): market.lend(player, club, live.books, random)
  takeOver(endLoanAt, 0): market.endLoan(player, live.books)

proc runMarket*(live: LiveMarket) =
  ## Take over the market from now on.
  live.planSquads
  live.computer.standInFor(planAllSquadsAt, proc (computer: Computer;
                                                  registers: Registers) =
    live.planAllSquads)
  live.shopAround
  live.movePlayers
