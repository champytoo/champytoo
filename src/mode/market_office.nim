## A transfer office that lets the rules of the market answer. Whoever has the market only says how
## to get at it.

import ../sim/[bids, board_answers, joining, market, moves, random, squad_planning, wages, worth]
import transfer_office
export market, moves, random, transfer_office

type
  MarketRule* = proc (market: var Market; random: var Random) {.gcsafe.}
  MarketOffice* = ref object of TransferOffice
    books*: Books

const forFirstEleven = 1

proc fail() {.noreturn.} = raise newException(CatchableError, "there is no market")

method consult*(office: MarketOffice; rule: MarketRule) {.base, gcsafe.} =
  ## Ask a rule that changes nothing, but may need luck.
  fail()

method apply*(office: MarketOffice; rule: MarketRule) {.base, gcsafe.} =
  ## Let a rule change the market.
  fail()

method storeUnhappiness*(office: MarketOffice; player: PlayerId) {.base, gcsafe.} =
  ## Keep that a player has got to know of a club that wants him, or will not let him go.
  fail()

template ask(office: MarketOffice; answer, question: untyped) =
  ## Put what a rule says about the `market` into `answer`. The rule may draw from `random`.
  var found: typeof(answer)
  office.consult(proc (market {.inject.}: var Market; random {.inject.}: var Random) =
    found = question)
  answer = found

template change(office: MarketOffice; action: untyped) =
  ## Let a rule change the `market`, which may draw from `random`.
  office.apply(proc (market {.inject.}: var Market; random {.inject.}: var Random) =
    action)

method estimateWorth*(office: MarketOffice; player: PlayerId; buyer: Option[ClubId]): float =
  office.ask(result): market.estimateWorth(player, freeOnContractEnd, buyer, random)

method askPrice*(office: MarketOffice; player: PlayerId; buyer: ClubId): float =
  office.ask(result): market.estimateWorth(player, WorthOf.asked, some(buyer), random)

method findStanding*(office: MarketOffice; club: ClubId; withFunds: bool): int =
  office.ask(result): (if withFunds: market[club].pull else: market[club].standing)

method countFunds*(office: MarketOffice; club: ClubId): float =
  office.ask(result): market[club].funds

method limitWage*(office: MarketOffice; club: ClubId; player: PlayerId): float =
  office.ask(result): market.limitWage(player, club, random)

method demandContract*(office: MarketOffice; player: PlayerId; club: ClubId;
                       isNewClub: bool): Contract =
  office.ask(result):
    market.demandContract(player, club,
                          if isNewClub: forLong else: market.player(player).findOutlook)

method findHindrance*(office: MarketOffice; team: ClubId; player: PlayerId; isLoan: bool;
                      replaces: Option[PlayerId]): Hindrance =
  office.ask(result): market.findHindrance(Approach(player: player, buyer: team,
                                                    replaces: replaces, isLoan: isLoan))

method askSeller*(office: MarketOffice; player: PlayerId; buyer: ClubId;
                  isLoan: bool): Option[Refusal] =
  ## The question can make the player unhappy.
  office.ask(result): market.findRefusal(Enquiry(player: player, buyer: buyer, isLoan: isLoan),
                                         random)
  office.storeUnhappiness(player)

method wouldTalk*(office: MarketOffice; player: PlayerId; club: ClubId): bool =
  office.ask(result):
    market.findReluctance(Invitation(player: player, buyer: club, isDesperate: true)).isNone

method wouldJoin*(office: MarketOffice; player: PlayerId; club: ClubId; isLoan: bool;
                  gain: int): bool =
  office.ask(result):
    market.findReluctance(Invitation(player: player, buyer: club, bonus: gain,
                                     isLoan: isLoan)).isNone

method findHomesickness*(office: MarketOffice; player: PlayerId; club: ClubId): int =
  office.ask(result): market.homesickness(market.player(player), club)

method hasEnough*(office: MarketOffice; player: PlayerId; club: ClubId;
                  contract: Contract): bool =
  office.ask(result): market.acceptsContract(player, club, contract, forLong)

method offerByComputer*(office: MarketOffice; player: PlayerId; club: ClubId): Contract =
  office.ask(result): market.offerContract(player, club, forLong, random)

method askBoards*(office: MarketOffice; player: PlayerId; buyer: ClubId): BoardView =
  office.ask(result): market.askBoards(player, buyer, price = 0)

method isFreeToJoin*(office: MarketOffice; player: PlayerId; club: ClubId): bool =
  office.ask(result): market.isReleasedFor(market.player(player), club)

method answerBid*(office: MarketOffice; place: BidPlace; moment: BidMoment) =
  office.change: market.answerBid(place, moment, random)

method raiseBid*(office: MarketOffice; place: BidPlace): bool =
  var isRaised: bool
  office.change: isRaised = market.raiseBid(place, random)
  isRaised

method askBoards*(office: MarketOffice; place: BidPlace; hasScolded: var bool): BoardView =
  var answer: BoardAnswer
  office.ask(answer): market.askBoards(place, random)
  let scolded = answer.scolded
  if scolded.isSome and not (answer.view == sellerObjects and hasScolded):
    var club = office.game.clubs[scolded.get]
    club.loseConfidence(answer.lostConfidence)
    office.storeClub(scolded.get, club)
    if answer.view == sellerObjects: hasScolded = true
  answer.view

method transfer*(office: MarketOffice; place: BidPlace; rejected: string) =
  let deal = office.readDeal(place.deal)
  let bid = deal.bids[place.bid]
  var move = Move(player: deal.player, newClub: bid.club, kind: bid.kind, fee: bid.value,
                  contract: bid.contract.get, isByTribunal: bid.isForced,
                  exchanges: bid.exchanges.len, rejected: rejected)
  for exchange in bid.exchanges: move.exchanged.add exchange.player
  office.change: market.transfer(move, office.books, random)

method transferExchange*(office: MarketOffice; place: BidPlace; number: int; club: ClubId) =
  let bid = office.readDeal(place.deal).bids[place.bid]
  let exchange = bid.exchanges[number]
  office.change:
    market.transfer(Move(player: exchange.player, newClub: club, kind: unlisted,
                         fee: exchange.worth, contract: exchange.contract.get,
                         exchanges: bid.exchanges.len, isSecret: true), office.books, random)

method beginLoan*(office: MarketOffice; player: PlayerId; club: ClubId) =
  office.change: market.lend(player, club, office.books, random)

method renewShortlist*(office: MarketOffice; club: ClubId) =
  office.change: market.planSquad(club, everything, office.books.releaser, random)

method endLoan*(office: MarketOffice; player: PlayerId) =
  office.change: market.endLoan(player, office.books)

method addToShortlist*(office: MarketOffice; club: ClubId; player: PlayerId; place: int) =
  office.change:
    market.game.putOnShortlist(club, place, ShortlistPlace(player: some(player),
                                                           importance: forFirstEleven),
                               random)

method removeFromShortlist*(office: MarketOffice; club: ClubId; player: PlayerId) =
  office.change: market.game.dropFromShortlist(club, player)

method changeMorale*(office: MarketOffice; player: PlayerId; by: int) =
  office.change: market.changeMorale(player, by, random)

method release*(office: MarketOffice; player: PlayerId) =
  office.change: market.release(player, market.game.freeTransfer.get, office.books)

method move*(office: MarketOffice; player: PlayerId; club: ClubId) =
  office.change:
    market.transfer(Move(player: player, newClub: club, kind: withoutFee), office.books, random)
