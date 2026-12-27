## What the port's pages for dealing with players need of the game in progress: they read and change
## it here, and ask the rules of the market.

import ../mode/transfer_office
import ../sim/[bids, board_answers, joining, market, moves, random, squad_planning, wages, worth]
import computer, fixes, guest_memory, layout, live_deals, live_market, live_random

type LiveOffice = ref object of TransferOffice
  live: LiveMarket

const
  isStopped = 0xA44961'u32.listed ## whether the days go by only when the player says so
  forFirstEleven = 1

proc newTransferOffice*(live: LiveMarket; keptBugs: set[Bug]): TransferOffice =
  LiveOffice(live: live, keepsCancelledOffers: keptCancelledOffers in keptBugs,
             cutsBosmanNews: cutBosmanNews in keptBugs,
             namesWrongClub: wrongExchangeClub in keptBugs)

template memory(office: LiveOffice): GuestMemory = office.live.computer.memory

template apply(office: LiveOffice; action: untyped) =
  ## Let a rule change the `market`, which may draw from `random`.
  office.live.change(proc (market {.inject.}: var Market; random {.inject.}: var Random) =
    action)

method readGame(office: LiveOffice): Game =
  office.live.open
  office.live.market.game

method look(office: LiveOffice) = office.live.open

method game(office: LiveOffice): lent Game = office.live.market.game

method storePlayer(office: LiveOffice; id: PlayerId; player: Player) =
  office.live.store(id, player)

method storeClub(office: LiveOffice; id: ClubId; club: Club) =
  office.live.store(id, club)

method readDeals(office: LiveOffice): seq[Deal] = office.memory.readDeals

method storeDeal(office: LiveOffice; number: int; deal: Deal) =
  office.memory.writeDeal(number, deal)

method readDeal(office: LiveOffice; number: int): Deal = office.memory.readDeal(number)

method countDeals(office: LiveOffice): int = office.memory.countDeals

method dropFinishedBids(office: LiveOffice; deal: int): bool = office.memory.dropFinishedBids(deal)

method readRandom(office: LiveOffice): Random = office.memory.readRandom

method storeRandom(office: LiveOffice; random: Random) = office.memory.writeRandom(random)

method estimateWorth(office: LiveOffice; player: PlayerId; buyer: Option[ClubId]): float =
  office.live.ask: market.estimateWorth(player, freeOnContractEnd, buyer, random)

method askPrice(office: LiveOffice; player: PlayerId; buyer: ClubId): float =
  office.live.ask: market.estimateWorth(player, WorthOf.asked, some(buyer), random)

method findStanding(office: LiveOffice; club: ClubId; withFunds: bool): int =
  office.live.ask: (if withFunds: market[club].pull else: market[club].standing)

method countFunds(office: LiveOffice; club: ClubId): float = office.live.ask: market[club].funds

method limitWage(office: LiveOffice; club: ClubId; player: PlayerId): float =
  office.live.ask: market.limitWage(player, club, random)

method demandContract(office: LiveOffice; player: PlayerId; club: ClubId;
                      isNewClub: bool): Contract =
  office.live.ask:
    market.demandContract(player, club,
                          if isNewClub: forLong else: market.player(player).findOutlook)

method findHindrance(office: LiveOffice; team: ClubId; player: PlayerId; isLoan: bool;
                     replaces: Option[PlayerId]): Hindrance =
  office.live.ask: market.findHindrance(Approach(player: player, buyer: team, replaces: replaces,
                                                 isLoan: isLoan))

method askSeller(office: LiveOffice; player: PlayerId; buyer: ClubId;
                 isLoan: bool): Option[Refusal] =
  office.live.askSeller(Enquiry(player: player, buyer: buyer, isLoan: isLoan))

method wouldTalk(office: LiveOffice; player: PlayerId; club: ClubId): bool =
  office.live.ask:
    market.findReluctance(Invitation(player: player, buyer: club, isDesperate: true)).isNone

method wouldJoin(office: LiveOffice; player: PlayerId; club: ClubId; isLoan: bool;
                 gain: int): bool =
  office.live.ask:
    market.findReluctance(Invitation(player: player, buyer: club, bonus: gain,
                                     isLoan: isLoan)).isNone

method findHomesickness(office: LiveOffice; player: PlayerId; club: ClubId): int =
  office.live.ask: market.homesickness(market.player(player), club)

method hasEnough(office: LiveOffice; player: PlayerId; club: ClubId; contract: Contract): bool =
  office.live.ask: market.acceptsContract(player, club, contract, forLong)

method offerByComputer(office: LiveOffice; player: PlayerId; club: ClubId): Contract =
  office.live.ask: market.offerContract(player, club, forLong, random)

method askBoards(office: LiveOffice; player: PlayerId; buyer: ClubId): BoardView =
  office.live.ask: market.askBoards(player, buyer, price = 0)

method isFreeToJoin(office: LiveOffice; player: PlayerId; club: ClubId): bool =
  office.live.ask: market.isReleasedFor(market.player(player), club)

method answerBid(office: LiveOffice; place: BidPlace; moment: BidMoment) =
  office.live.change(proc (market: var Market; random: var Random) =
    market.answerBid(place, moment, random))

method raiseBid(office: LiveOffice; place: BidPlace): bool =
  var isRaised: bool
  office.apply: isRaised = market.raiseBid(place, random)
  isRaised

method askBoards(office: LiveOffice; place: BidPlace; hasScolded: var bool): BoardView =
  let answer = office.live.ask: market.askBoards(place, random)
  let scolded = answer.scolded
  if scolded.isSome and not (answer.view == sellerObjects and hasScolded):
    var club = office.live.market.club(scolded.get)
    club.loseConfidence(answer.lostConfidence)
    office.storeClub(scolded.get, club)
    if answer.view == sellerObjects: hasScolded = true
  answer.view

method transfer(office: LiveOffice; place: BidPlace; rejected: string) =
  let deal = office.readDeal(place.deal)
  let bid = deal.bids[place.bid]
  var move = Move(player: deal.player, newClub: bid.club, kind: bid.kind, fee: bid.value,
                  contract: bid.contract.get, isByTribunal: bid.isForced,
                  exchanges: bid.exchanges.len, rejected: rejected)
  for exchange in bid.exchanges: move.exchanged.add exchange.player
  office.apply: market.transfer(move, office.live.books, random)

method transferExchange(office: LiveOffice; place: BidPlace; number: int; club: ClubId) =
  let bid = office.readDeal(place.deal).bids[place.bid]
  let exchange = bid.exchanges[number]
  office.apply:
    market.transfer(Move(player: exchange.player, newClub: club, kind: unlisted,
                         fee: exchange.worth, contract: exchange.contract.get,
                         exchanges: bid.exchanges.len, isSecret: true),
                    office.live.books, random)

method beginLoan(office: LiveOffice; player: PlayerId; club: ClubId) =
  office.apply: market.lend(player, club, office.live.books, random)

method renewShortlist(office: LiveOffice; club: ClubId) =
  office.apply: market.planSquad(club, everything, office.live.books.releaser, random)

method endLoan(office: LiveOffice; player: PlayerId) =
  office.apply: market.endLoan(player, office.live.books)

method addToShortlist(office: LiveOffice; club: ClubId; player: PlayerId; place: int) =
  office.apply:
    market.game.putOnShortlist(club, place, ShortlistPlace(player: some(player),
                                                           importance: forFirstEleven))

method removeFromShortlist(office: LiveOffice; club: ClubId; player: PlayerId) =
  office.apply: market.game.dropFromShortlist(club, player)

method stopGoingOn(office: LiveOffice) = office.memory.write(isStopped, 1'u8)

method changeMorale(office: LiveOffice; player: PlayerId; change: int) =
  office.apply: market.changeMorale(player, change, random)

method release(office: LiveOffice; player: PlayerId) =
  office.apply: market.release(player, market.game.freeTransfer.get, office.live.books)

method move(office: LiveOffice; player: PlayerId; club: ClubId) =
  office.apply:
    market.transfer(Move(player: player, newClub: club, kind: withoutFee), office.live.books,
                    random)
