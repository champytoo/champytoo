## How a player leaves a club and comes to another one, and which fees were the highest.

import ../[games, random]
import ../matches/permits
import ../players/careers
import ../teams/squads
import contracts, market, shortlists, squad_planning, transfers, wages, worth

export careers, permits, transfers

# --- Fee records ---
# The dearest transfers of clubs, countries and the world.

type
  BrokenRecord* = enum
    ## The best record that a transfer has broken.
    noRecord, clubRecord, nationalRecord, worldRecord
  PlayerNames* = tuple[first, second: int]
    ## The names of a player as places in the lists of names, which stay when he has retired.

func replace(record: var FeeRecord; transfer: Transfer; names: PlayerNames; otherClub: ClubId;
             newClub: Option[ClubId]) =
  record = FeeRecord(date: some(transfer.date), firstName: names.first, secondName: names.second,
                     otherClub: some(otherClub), newClub: newClub, fee: transfer.fee,
                     tribunals: ord(transfer.isByTribunal), exchanges: transfer.exchanges)

func breakRecords(game: var Game; transfer: Transfer; names: PlayerNames): BrokenRecord =
  ## Note a transfer wherever it is the dearest. A record of a club or country counts as broken only
  ## if nothing before the game began was dearer.
  let country = game.clubs[transfer.newClub].nation
  template sale: untyped = game.clubs[transfer.oldClub].dearestSale
  template buyer: untyped = game.clubs[transfer.newClub]
  template nation: untyped = game.clubs[country.get]
  if transfer.fee > sale.fee: sale.replace(transfer, names, transfer.newClub, sale.newClub)
  result = noRecord
  if transfer.fee > buyer.dearestPurchase.fee:
    buyer.dearestPurchase.replace(transfer, names, transfer.oldClub, buyer.dearestPurchase.newClub)
    if transfer.fee > buyer.transferRecord: result = clubRecord
  if country.isSome and transfer.fee > nation.dearestPurchase.fee:
    nation.dearestPurchase.replace(transfer, names, transfer.oldClub, some(transfer.newClub))
    if transfer.fee > nation.transferRecord: result = nationalRecord
  if transfer.fee > game.dearestTransfer.fee:
    game.dearestTransfer.replace(transfer, names, transfer.oldClub, some(transfer.newClub))
    result = worldRecord

# --- Moves ---
# How a player leaves a club and comes to another one, for good or on loan.

type
  Move* = object
    ## A player changes clubs.
    player*: PlayerId
    newClub*: ClubId
    kind*: TransferKind
    contract*: Contract
    fee*: float
    isByTribunal*: bool
    exchanges*: int ## how many players go the other way as a part of the price
    exchanged*: seq[PlayerId] ## who they are
    becomesManager*: bool
    isSecret*: bool ## nobody is told, because it is a part of another transfer
    rejected*: seq[string] ## the clubs that he did not want
  MoveNewsKind* = enum
    waitsForSeason, cannotPlayInCup, hasSigned
  MoveNews* = object
    ## What people are told about it.
    move*: Move
    oldClub*: ClubId
    case kind*: MoveNewsKind
    of waitsForSeason: discard
    of cannotPlayInCup:
      cup*: CompetitionId
      eligibility*: Eligibility
    of hasSigned:
      broken*: BrokenRecord
  Books* = object
    ## What is written down about players elsewhere, and who reads it. Each changes only what it
    ## says here.
    marksExchanges*: bool
      ## Write into the career of a player who was a part of the price for another one that a
      ## tribunal set his fee, as the original does?
    openCareer*: proc (market: var Market; id: PlayerId) {.noSideEffect, gcsafe.}
      ## Get the career of a player, and write down what he has done for his club so far.
    noteTeam*: proc (market: var Market; id: PlayerId; team: ClubId; arrival: Option[Arrival])
      {.noSideEffect, gcsafe.} ## Go on with it at a club, and count what he did there this season.
    closeCareer*: proc (id: PlayerId) {.noSideEffect, gcsafe.}
    readNames*: proc (market: Market; id: PlayerId): PlayerNames {.noSideEffect, gcsafe.}
    findCups*: proc (market: Market; club: ClubId): EuropeanCups {.noSideEffect, gcsafe.}
    readEligibilities*: proc (id: PlayerId): Eligibilities {.noSideEffect, gcsafe.}
    storeEligibilities*: proc (id: PlayerId; own: Eligibilities) {.noSideEffect, gcsafe.}
    listTransfer*: proc (market: Market; transfer: Transfer) {.noSideEffect, gcsafe.}
      ## Put it into the list of transfers.
    tellManagers*: proc (market: Market; transfer: Transfer; names: PlayerNames;
                         directions: set[Direction]) {.noSideEffect, gcsafe.}
      ## Write it into the careers of those who manage the old club or the new one.
    tell*: proc (market: var Market; news: MoveNews; random: var Random) {.noSideEffect, gcsafe.}

const weeks = 52 # in a year

func leave(market: var Market; id: PlayerId; club: ClubId) =
  market.game.clubs[club].takeOffShirt(id)
  market.game.clubs[club].leaveSquad(id)

func rate(market: var Market; club: ClubId) =
  market.game.rateSquad(club)
  market.lookAgain(club)

func sign(market: var Market; move: Move; random: var Random) =
  ## A player begins a new contract. His club wants more for him than it has paid, if he is worth it
  ## and earns much.
  template player: untyped = market.game.players[move.player]
  let contract = move.contract
  player.wage = contract.wage
  player.contractEnds = contract.ends
  player.bonuses = contract.bonuses
  player.clauses = contract.clauses
  player.dueClauses = {} # those of the old contract
  player.daysOutOfContract = 0
  player.isContractOver = false
  player.offer = none(Contract)
  player.hasWorkPermit = true
  player.joined = some(market.today)
  player.transferStatus = keptByClub
  let years = contract.ends.get(Date(year: 1900)).year - market.today.year
  let worth = market.estimateWorth(move.player, untroubled, none(ClubId), random)
  player.askingPrice = max(move.fee, min(worth, float(years) * contract.wage * weeks))
  if stuckPrice notin market.kept: player.isPriceFixed = false # that was up to the old club

func bar(market: var Market; news: MoveNews; books: Books; random: var Random) =
  ## Find out in which competitions a player cannot play yet, and tell his new manager.
  let club = news.move.newClub
  let (cups, isTooLate) = (books.findCups(market, club), market.game.isTooLateForSeason)
  var barred: seq[tuple[cup: CompetitionId; eligibility: Eligibility]]
  var own = books.readEligibilities(news.move.player)
  for cup in market.game.changeClub(own, cups): barred.add (cup, own[int(cup)])
  books.storeEligibilities(news.move.player, own)
  if not market[club].isLedByHuman: return
  if isTooLate and market.playsAgain(club):
    books.tell(market, MoveNews(move: news.move, oldClub: news.oldClub, kind: waitsForSeason),
               random)
  for (cup, eligibility) in barred:
    books.tell(market, MoveNews(move: news.move, oldClub: news.oldClub, kind: cannotPlayInCup,
                                cup: cup, eligibility: eligibility), random)

func forget(market: var Market; id: PlayerId; club: ClubId; mayPlan: bool; release: ReleasePlayer;
            random: var Random) =
  ## A club does not want a player any more, as another one has him or because he has come. It looks
  ## for somebody else instead if it is summer or a good club, or if he would have been an addition.
  const (summer, goodPull) = (6 .. 8, 130)
  let number = market.club(club).findOnShortlist(id)
  if number.isNone: return
  let isAddition = market.club(club).shortlist[number.get].insteadOf.isNone
  market.game.dropFromShortlist(club, id)
  if market[club].isLedByHuman: return
  if mayPlan and (isAddition or market.today.month in summer or market[club].pull >= goodPull):
    market.planSquad(club, whomToBuy, release, random)

func endLoan*(market: var Market; id: PlayerId; books: Books) =
  ## A player goes back to his own club.
  const daysCounted = 30
  template player: untyped = market.game.players[id]
  let borrower = player.loanClub.get
  books.openCareer(market, id)
  market.leave(id, borrower)
  player.isOnLoan = false
  player.daysAfterLoan = daysCounted
  dec market.game.clubs[borrower].borrowed
  books.noteTeam(market, id, player.club.get, none(Arrival))
  books.closeCareer(id)

func isNews(market: Market; transfer: Transfer; broken: BrokenRecord): bool =
  ## Is it worth a page? What costs much is, and who is well known, and what a person is part of.
  const (recordFee, highFee, enormousFee, wellKnown) = (2e6, 3e6, 4e6, 170)
  template player: untyped = market.game.players[transfer.player]
  let (one, other) = (market[transfer.oldClub], market[transfer.newClub])
  let fee = transfer.fee
  broken != noRecord and fee >= recordFee and other.isPlayed or
    fee > highFee and (one.isPlayed or other.isPlayed) or fee > enormousFee or
    player.nationalSeason.games + player.caps != 0 and player.reputation > wellKnown or
    one.isLedByHuman or other.isLedByHuman

func write(market: var Market; move: Move; oldClub: ClubId; books: Books; random: var Random) =
  ## Write a transfer down wherever it belongs.
  let transfer = Transfer(date: market.today, player: move.player, oldClub: oldClub,
                          newClub: move.newClub, kind: move.kind, fee: move.fee,
                          isByTribunal: move.isByTribunal, exchanges: move.exchanges)
  let names = books.readNames(market, move.player)
  books.listTransfer(market, transfer)
  if move.kind <= contractEnding:
    books.tellManagers(market, transfer, names, {playersIn, playersOut})
  let broken = market.game.breakRecords(transfer, names)
  if not market.isNews(transfer, broken) or move.isSecret or
      market.areTied(oldClub, move.newClub): return
  books.tell(market, MoveNews(move: move, oldClub: oldClub, kind: hasSigned, broken: broken),
             random)

func release*(market: var Market; id: PlayerId; wayOut: ClubId; books: Books) =
  ## A club lets a player go without a new one: to the end of his career, or to look for a club.
  template player: untyped = market.game.players[id]
  let oldClub = player.club.get
  let isListed = oldClub == market.game.minorTeam.get or oldClub notin market.game.standIns
  books.openCareer(market, id)
  market.leave(id, oldClub)
  if not player.isContractOver:
    market.game.clubs[oldClub].accounts[playerWages] += player.findCompensation(market.today)
  market.rate(oldClub)
  player.club = some(wayOut)
  if player.isOnLoan: market.endLoan(id, books)
  player.settled = 0
  player.isContractOver = true
  player.contractEnds = some(market.today)
  player.wage = 0
  player.transferStatus = released
  player.refusedOffer = 0
  if isListed:
    let transfer = Transfer(date: market.today, player: id, oldClub: oldClub,
                            newClub: market.game.freeTransfer.get, kind: withoutFee)
    books.listTransfer(market, transfer)
    books.tellManagers(market, transfer, books.readNames(market, id), {playersOut})
  books.closeCareer(id)

func releaser*(books: Books): ReleasePlayer =
  ## How the computer's clubs release a player.
  result = proc (market: var Market; id: PlayerId; random: var Random) =
    market.release(id, market.game.freeTransfer.get, books)

func transfer*(market: var Market; move: Move; books: Books; random: var Random) =
  ## A player goes to another club for good.
  template player: untyped = market.game.players[move.player]
  let (id, oldClub, newClub) = (move.player, player.club.get, move.newClub)
  let isMarked = move.isSecret and books.marksExchanges
  let arrival = Arrival(kind: move.kind, fee: move.fee, isInExchange: isMarked,
                        isByTribunal: move.isByTribunal or isMarked, exchanges: move.exchanges)
  books.openCareer(market, id)
  market.leave(id, oldClub)
  market.rate(oldClub)
  player.club = some(newClub)
  market.game.enterSquad(newClub, id)
  books.noteTeam(market, id, newClub, some(arrival))
  market.rate(newClub)
  let isWithinClub = market.areTied(oldClub, newClub)
  if not isWithinClub: market.sign(move, random)
  elif player.transferStatus == forLoan and releasedReserves notin market.kept:
    player.transferStatus = undecided # else the reserves let him go for nothing
  player.refusedOffer = 0
  if not isWithinClub:
    market.bar(MoveNews(move: move, oldClub: oldClub, kind: waitsForSeason), books, random)
  market.changeMorale(id, (100 - player.settled) * 10 div 100 + 10, random)
  for club in market.game.clubs.ids:
    if not market[club].isLedByHuman or club == newClub:
      market.forget(id, club, mayPlan = club != newClub, books.releaser, random)
  market.write(move, oldClub, books, random)
  books.closeCareer(id)

func moveToReserves*(market: var Market; id: PlayerId; books: Books; random: var Random) =
  ## A player goes to the reserve team of his club.
  let reserves = market.club(market.player(id).club.get).reserves.get
  market.transfer(Move(player: id, newClub: reserves, kind: withoutFee), books, random)

func bringAlong*(market: var Market; id: PlayerId; club: ClubId; books: Books;
                 random: var Random) =
  ## A new manager who still plays comes to his club as a player too.
  template member: untyped = market.game.players[id]
  let contract = market.offerContract(id, club, member.findOutlook, random)
  member.replaceContract(contract)
  market.transfer(Move(player: id, newClub: club, kind: asPlayerManager, contract: contract,
                       becomesManager: true), books, random)

func lend*(market: var Market; id: PlayerId; club: ClubId; books: Books; random: var Random) =
  ## A player goes to another club on loan.
  template player: untyped = market.game.players[id]
  let owner = player.club.get
  books.openCareer(market, id)
  market.game.clubs[owner].takeOffShirt(id)
  player.loanClub = some(club)
  player.transferStatus = undecided
  player.loanUse = unused
  player.isOnLoan = true
  let transfer = Transfer(date: market.today, player: id, oldClub: owner, newClub: club,
                          kind: onLoan)
  books.noteTeam(market, id, club, some(Arrival(kind: onLoan)))
  inc market.game.clubs[club].borrowed
  inc market.game.clubs[club].borrowedThisSeason
  if not market[club].isLedByHuman:
    market.forget(id, club, mayPlan = false, books.releaser, random)
  books.listTransfer(market, transfer)
  books.closeCareer(id)
