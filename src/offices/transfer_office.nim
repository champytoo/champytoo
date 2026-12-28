## The rules of the market, for the pages on which people deal with players.

import ../sim/[bids, board_answers, deals, games, hindrances, joining, selling, shortlists,
               squad_planning, teams, wages, worth]
import own_people except Standing
export deals, games, hindrances, selling, shortlists, teams

type TransferOffice* = ref object
  people: OwnPeople
  # Bugs of the original:
  keepsCancelledOffers*: bool ## leaving the page of a bid that is adjusted keeps the changes
  cutsBosmanNews*: bool ## the news that a player goes for nothing does not say who and where
  namesWrongClub*: bool ## the players whom a club would exchange are said to be the other one's

const forFirstEleven = 1

proc newTransferOffice*(people: OwnPeople): TransferOffice =
  let mistakes = people.mistakes
  TransferOffice(people: people, keepsCancelledOffers: keptCancelledOffers in mistakes,
                 cutsBosmanNews: cutBosmanNews in mistakes,
                 namesWrongClub: wrongExchangeClub in mistakes)

template world(office: TransferOffice): untyped = office.people.world

func game*(office: TransferOffice): var Game = office.world.game
  ## The game itself. Whoever changes what others think of a club, such as its money, also calls
  ## `look` afterwards.

func deals*(office: TransferOffice): var seq[Deal] = office.world.deals
  ## All deals that are going on.

func random*(office: TransferOffice): var Random = office.world.random

proc look*(office: TransferOffice) =
  ## Get to know what has changed elsewhere.
  let people = office.people
  people.onMarket: people.market.lookAgain

proc storeDeal*(office: TransferOffice; number: int; deal: Deal) =
  ## Keep what was changed in a deal, or one more with the next number.
  if number == office.deals.len: office.deals.add deal else: office.deals[number] = deal

proc dropFinishedBids*(office: TransferOffice; deal: int): bool {.discardable.} =
  ## Take the bids that are not active any more out of a deal, and the deal away if none is left.
  ## Returns whether it goes on.
  office.deals.dropFinishedBids(deal)

proc stopGoingOn*(office: TransferOffice) = office.world.plan.waitsForPlayer = true
  ## Let the days not go by on their own any longer, because somebody has to act.

template change(office: TransferOffice; action: untyped) =
  ## Let a rule change the `market`, which may draw from `random`, and tell everybody.
  let people {.inject.} = office.people
  template market: untyped {.inject, used.} = people.market
  template random: untyped {.inject, used.} = people.random
  people.onMarket: action
  people.showNews

proc estimateWorth*(office: TransferOffice; player: PlayerId; buyer = none(ClubId)): float =
  ## What a player is worth in pounds, to anybody or to a certain club.
  office.people.ask: market.estimateWorth(player, freeOnContractEnd, buyer, random)

proc askPrice*(office: TransferOffice; player: PlayerId; buyer: ClubId): float =
  ## What his club wants for a player if this one buys him.
  office.people.ask: market.estimateWorth(player, WorthOf.asked, some(buyer), random)

proc findStanding*(office: TransferOffice; club: ClubId; withFunds: bool): int =
  ## How good a club is, up to 200, also by what it can spend or not.
  office.people.ask: (if withFunds: market[club].pull else: market[club].standing)

proc countFunds*(office: TransferOffice; club: ClubId): float =
  ## How much a club can spend.
  office.people.ask: market[club].funds

proc limitWage*(office: TransferOffice; club: ClubId; player: PlayerId): float =
  ## What a club would pay such a player for a week, before it knows what he wants.
  office.people.ask: market.limitWage(player, club, random)

proc demandContract*(office: TransferOffice; player: PlayerId; club: ClubId;
                     isNewClub: bool): Contract =
  ## What a player wants from a club.
  office.people.ask:
    market.demandContract(player, club,
                          if isNewClub: forLong else: market.player(player).findOutlook)

proc findHindrance*(office: TransferOffice; team: ClubId; player: PlayerId; isLoan: bool;
                    replaces = none(PlayerId)): Hindrance =
  ## Can a club begin talks about a player, whom it wants in the place of another one?
  office.people.ask: market.findHindrance(Approach(player: player, buyer: team, replaces: replaces,
                                                   isLoan: isLoan))

proc askSeller*(office: TransferOffice; player: PlayerId; buyer: ClubId;
                isLoan: bool): Option[Refusal] =
  ## Why his club does not talk to one that would like to have a player, if so. The question can
  ## make the player unhappy.
  office.people.ask: market.findRefusal(Enquiry(player: player, buyer: buyer, isLoan: isLoan),
                                        random)

proc wouldTalk*(office: TransferOffice; player: PlayerId; club: ClubId): bool =
  ## Would a player think about joining a club?
  office.people.ask:
    market.findReluctance(Invitation(player: player, buyer: club, isDesperate: true)).isNone

proc wouldJoin*(office: TransferOffice; player: PlayerId; club: ClubId; isLoan: bool;
                gain = 0): bool =
  ## The same for one who has to be won over, whom so many points speak for the club already.
  office.people.ask:
    market.findReluctance(Invitation(player: player, buyer: club, bonus: gain,
                                     isLoan: isLoan)).isNone

proc findHomesickness*(office: TransferOffice; player: PlayerId; club: ClubId): int =
  ## How much a player minds, below 0, that a club is far from his own.
  office.people.ask: market.homesickness(market.player(player), club)

proc hasEnough*(office: TransferOffice; player: PlayerId; club: ClubId; contract: Contract): bool =
  ## Would a player sign this contract with a new club?
  office.people.ask: market.acceptsContract(player, club, contract, forLong)

proc offerByComputer*(office: TransferOffice; player: PlayerId; club: ClubId): Contract =
  ## What a club that the computer leads offers a player who is to come.
  office.people.ask: market.offerContract(player, club, forLong, random)

proc isFreeToJoin*(office: TransferOffice; player: PlayerId; club: ClubId): bool =
  ## Does a clause in his contract let a player go to a club that is bigger?
  office.people.ask: market.isReleasedFor(market.player(player), club)

proc askBoards*(office: TransferOffice; player: PlayerId; buyer: ClubId): BoardView =
  ## What the boards say if a player goes to another club for nothing.
  office.people.ask: market.askBoards(player, buyer, price = 0)

proc askBoards*(office: TransferOffice; place: BidPlace; hasScolded: var bool): BoardView =
  ## What the boards say about a bid that all others agree to. A board that refuses blames its
  ## manager, but only once for each deal.
  let answer = office.people.ask: market.askBoards(place, random)
  let scolded = answer.scolded
  if scolded.isSome and not (answer.view == sellerObjects and hasScolded):
    office.game.clubs[scolded.get].loseConfidence(answer.lostConfidence)
    if answer.view == sellerObjects: hasScolded = true
  answer.view

proc answerBid*(office: TransferOffice; place: BidPlace; moment: BidMoment) =
  ## Let a club that the computer leads decide about a bid.
  office.change: market.answerBid(place, moment, random)

proc raiseBid*(office: TransferOffice; place: BidPlace): bool =
  ## Let a club that the computer leads offer as much as the others. False if it does not want to.
  office.change: result = market.raiseBid(place, random)

proc transfer*(office: TransferOffice; place: BidPlace; rejected: string) =
  ## Let the player join the club of a bid under his new contract, and tell the world, also which
  ## clubs he has rejected.
  template deal: untyped = office.deals[place.deal]
  template bid: untyped = deal.bids[place.bid]
  var move = Move(player: deal.player, newClub: bid.club, kind: bid.kind, fee: bid.value,
                  contract: bid.contract.get, isByTribunal: bid.isForced,
                  exchanges: bid.exchanges.len, rejected: rejected)
  for exchange in bid.exchanges: move.exchanged.add exchange.player
  office.change: market.transfer(move, people.books, random)

proc transferExchange*(office: TransferOffice; place: BidPlace; number: int; club: ClubId) =
  ## The same for a player whom that club gives for him, to the club that he was with.
  template bid: untyped = office.deals[place.deal].bids[place.bid]
  template exchange: untyped = bid.exchanges[number]
  let move = Move(player: exchange.player, newClub: club, kind: unlisted, fee: exchange.worth,
                  contract: exchange.contract.get, exchanges: bid.exchanges.len, isSecret: true)
  office.change: market.transfer(move, people.books, random)

proc beginLoan*(office: TransferOffice; player: PlayerId; club: ClubId) =
  ## Send a player to another club for a while.
  office.change: market.lend(player, club, people.books, random)

proc endLoan*(office: TransferOffice; player: PlayerId) =
  ## Send a player back to his own club.
  office.change: market.endLoan(player, people.books)

proc renewShortlist*(office: TransferOffice; club: ClubId) =
  ## Let a club that the computer leads think anew about whom it needs.
  office.change: market.planSquad(club, everything, people.books.releaser, random)

proc addToShortlist*(office: TransferOffice; club: ClubId; player: PlayerId; place: int) =
  office.change:
    market.game.putOnShortlist(club, place, ShortlistPlace(player: some(player),
                                                           importance: forFirstEleven), random)

proc removeFromShortlist*(office: TransferOffice; club: ClubId; player: PlayerId) =
  office.change: market.game.dropFromShortlist(club, player)

proc changeMorale*(office: TransferOffice; player: PlayerId; by: int) =
  ## Something makes a player more or less happy. How much is partly chance.
  office.change: market.changeMorale(player, by, random)

proc release*(office: TransferOffice; player: PlayerId) =
  ## Let a player go for nothing.
  office.change: market.release(player, market.game.freeTransfer.get, people.books)

proc move*(office: TransferOffice; player: PlayerId; club: ClubId) =
  ## Send a player from his club to its reserves, or back.
  office.change:
    market.transfer(Move(player: player, newClub: club, kind: withoutFee), people.books, random)
