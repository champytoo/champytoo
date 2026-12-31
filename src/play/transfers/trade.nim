## The rules of the market, for the pages on which people deal with players, and a day of a deal.

import std/options
import ../../sim/[games, teams]
import ../../sim/transfers/[bids, contracts, deals, joining, shortlists, squad_planning, wages,
                            worth]
import ../../ui/[display, languages, names]
import ../everybody except Standing

export bugs, deals, games, bids, joining, shortlists, teams

# --- Trade ---
# What the pages can ask and do. The market only has the game while it works on that.

type Trade* = ref object
  people: People

const forFirstEleven = 1 ## how important somebody is who would play

proc newTrade*(people: People): Trade = Trade(people: people)

func kept*(trade: Trade): set[Bug] = trade.people.kept
  ## The bugs of the original that stay.

template world(trade: Trade): untyped = trade.people.world

func game*(trade: Trade): var Game = trade.world.game
  ## The game itself. Whoever changes what others think of a club, such as its money, also calls
  ## `look` afterwards.

func deals*(trade: Trade): var seq[Deal] = trade.world.deals
  ## All deals that are going on.

func random*(trade: Trade): var Random = trade.world.random

proc look*(trade: Trade) =
  ## Get to know what has changed elsewhere.
  let people = trade.people
  people.onMarket: people.market.lookAgain

proc storeDeal*(trade: Trade; number: int; deal: Deal) =
  ## Keep what was changed in a deal, or one more with the next number.
  if number == trade.deals.len: trade.deals.add deal else: trade.deals[number] = deal

proc dropFinishedBids*(trade: Trade; deal: int): bool {.discardable.} =
  ## Take the bids that are not active any more out of a deal, and the deal away if none is left.
  ## Returns whether it goes on.
  trade.deals.dropFinishedBids(deal)

proc stopGoingOn*(trade: Trade) = trade.world.plan.waitsForPlayer = true
  ## Let the days not go by on their own any longer, because somebody has to act.

template change(trade: Trade; action: untyped) =
  ## Let a rule change the `market`, which may draw from `random`, and tell everybody.
  let people {.inject.} = trade.people
  template market: untyped {.inject, used.} = people.market
  template random: untyped {.inject, used.} = people.random
  people.onMarket: action
  people.showNews

proc estimateWorth*(trade: Trade; player: PlayerId; buyer = none(ClubId)): float =
  ## What a player is worth in pounds, to anybody or to a certain club.
  trade.people.ask: market.estimateWorth(player, freeOnContractEnd, buyer, random)

proc askPrice*(trade: Trade; player: PlayerId; buyer: ClubId): float =
  ## What his club wants for a player if this one buys him.
  trade.people.ask: market.estimateWorth(player, WorthOf.asked, some(buyer), random)

proc findStanding*(trade: Trade; club: ClubId; withFunds: bool): int =
  ## How good a club is, up to 200, also by what it can spend or not.
  trade.people.ask: (if withFunds: market[club].pull else: market[club].standing)

proc countFunds*(trade: Trade; club: ClubId): float =
  ## How much a club can spend.
  trade.people.ask: market[club].funds

proc limitWage*(trade: Trade; club: ClubId; player: PlayerId): float =
  ## What a club would pay such a player for a week, before it knows what he wants.
  trade.people.ask: market.limitWage(player, club, random)

proc demandContract*(trade: Trade; player: PlayerId; club: ClubId;
                     isNewClub: bool): Contract =
  ## What a player wants from a club.
  trade.people.ask:
    market.demandContract(player, club,
                          if isNewClub: forLong else: market.player(player).wishedTerm)

proc findHindrance*(trade: Trade; team: ClubId; player: PlayerId; isLoan: bool;
                    replaces = none(PlayerId)): Hindrance =
  ## Can a club begin talks about a player, whom it wants in the place of another one?
  trade.people.ask: market.findHindrance(Approach(player: player, buyer: team, replaces: replaces,
                                                  isLoan: isLoan))

proc askSeller*(trade: Trade; player: PlayerId; buyer: ClubId;
                isLoan: bool): Option[Refusal] =
  ## Why his club does not talk to one that would like to have a player, if so.
  trade.people.ask: market.findRefusal(Enquiry(player: player, buyer: buyer, isLoan: isLoan),
                                       random)

proc wouldTalk*(trade: Trade; player: PlayerId; club: ClubId): bool =
  ## Would a player think about joining a club?
  trade.people.ask:
    market.findReluctance(Invitation(player: player, buyer: club, isDesperate: true)).isNone

proc wouldJoin*(trade: Trade; player: PlayerId; club: ClubId; isLoan: bool;
                gain = 0): bool =
  ## The same for one who has to be won over, whom so many points speak for the club already.
  trade.people.ask:
    market.findReluctance(Invitation(player: player, buyer: club, bonus: gain,
                                     isLoan: isLoan)).isNone

proc findHomesickness*(trade: Trade; player: PlayerId; club: ClubId): int =
  ## How much a player minds, below 0, that a club is far from his own.
  trade.people.ask: market.homesickness(market.player(player), club)

proc hasEnough*(trade: Trade; player: PlayerId; club: ClubId; contract: Contract): bool =
  ## Would a player sign this contract with a new club?
  trade.people.ask: market.acceptsContract(player, club, contract, forLong)

proc offerByComputer*(trade: Trade; player: PlayerId; club: ClubId): Contract =
  ## What a club that the computer leads offers a player who is to come.
  trade.people.ask: market.offerContract(player, club, forLong, random)

proc isFreeToJoin*(trade: Trade; player: PlayerId; club: ClubId): bool =
  ## Does a clause in his contract let a player go to a club that is bigger?
  trade.people.ask: market.isReleasedFor(market.player(player), club)

proc askBoards*(trade: Trade; player: PlayerId; buyer: ClubId): BoardView =
  ## What the boards say if a player goes to another club for nothing.
  trade.people.ask: market.askBoards(player, buyer, price = 0)

proc askBoards*(trade: Trade; place: BidPlace; hasScolded: var bool): BoardView =
  ## What the boards say about a bid that all others agree to. A board that refuses blames its
  ## manager, but only once for each deal.
  let answer = trade.people.ask: market.askBoards(place, random)
  let scolded = answer.scolded
  if scolded.isSome and not (answer.view == sellerObjects and hasScolded):
    trade.game.clubs[scolded.get].loseConfidence(answer.lostConfidence)
    if answer.view == sellerObjects: hasScolded = true
  answer.view

proc answerBid*(trade: Trade; place: BidPlace; moment: BidMoment) =
  ## Let a club that the computer leads decide about a bid.
  trade.change: market.answerBid(place, moment, random)

proc raiseBid*(trade: Trade; place: BidPlace): bool =
  ## Let a club that the computer leads offer as much as the others. False if it does not want to.
  trade.change: result = market.raiseBid(place, random)

proc transfer*(trade: Trade; place: BidPlace; rejected: seq[string]) =
  ## Let the player join the club of a bid under his new contract, and tell the world, also which
  ## clubs he has rejected.
  template deal: untyped = trade.deals[place.deal]
  template bid: untyped = deal.bids[place.bid]
  var move = Move(player: deal.player, newClub: bid.club, kind: bid.kind, fee: bid.value,
                  contract: bid.contract.get, isByTribunal: bid.isForced,
                  exchanges: bid.exchanges.len, rejected: rejected)
  for exchange in bid.exchanges: move.exchanged.add exchange.player
  trade.change: market.transfer(move, people.books, random)

proc transferExchange*(trade: Trade; place: BidPlace; number: int; club: ClubId) =
  ## The same for a player whom that club gives for him, to the club that he was with.
  template bid: untyped = trade.deals[place.deal].bids[place.bid]
  template exchange: untyped = bid.exchanges[number]
  let move = Move(player: exchange.player, newClub: club, kind: unlisted, fee: exchange.worth,
                  contract: exchange.contract.get, exchanges: bid.exchanges.len, isSecret: true)
  trade.change: market.transfer(move, people.books, random)

proc beginLoan*(trade: Trade; player: PlayerId; club: ClubId) =
  ## Send a player to another club for a while.
  trade.change: market.lend(player, club, people.books, random)

proc endLoan*(trade: Trade; player: PlayerId) =
  ## Send a player back to his own club.
  trade.change: market.endLoan(player, people.books)

proc renewShortlist*(trade: Trade; club: ClubId) =
  ## Let a club that the computer leads think anew about whom it needs.
  trade.change: market.planSquad(club, everything, people.books.releaser, random)

proc addToShortlist*(trade: Trade; club: ClubId; player: PlayerId; place: int) =
  trade.change:
    market.game.putOnShortlist(club, place, ShortlistPlace(player: some(player),
                                                           importance: forFirstEleven), random)

proc removeFromShortlist*(trade: Trade; club: ClubId; player: PlayerId) =
  trade.change: market.game.dropFromShortlist(club, player)

proc changeMorale*(trade: Trade; player: PlayerId; by: int) =
  ## Something makes a player more or less happy. How much is partly chance.
  trade.change: market.changeMorale(player, by, random)

proc release*(trade: Trade; player: PlayerId) =
  ## Let a player go for nothing.
  trade.change: market.release(player, market.game.freeTransfer.get, people.books)

proc move*(trade: Trade; player: PlayerId; club: ClubId) =
  ## Send a player from his club to its reserves, or back.
  trade.change:
    market.transfer(Move(player: player, newClub: club, kind: withoutFee), people.books, random)

# --- Deal day ---
# One day of a deal: what all who take part in it work with.

type
  DealDay* = object
    display*: Display
    trade*: Trade
    number*: int ## of the deal
    deal*: Deal

template game*(day: DealDay): untyped = day.trade.game

template player*(day: DealDay): untyped = day.game.players[day.deal.player]

func seller*(day: DealDay): ClubId = day.player.club.get

func isReleased*(day: DealDay): bool = day.player.transferStatus == released

func isHuman*(day: DealDay; club: ClubId): bool = day.game.isLedByHuman(club)

func countriesHear*(display: Display): bool = quietCountries notin display.settings.preferences
  ## Does who leads a country want to hear of the players on its shortlist?

func listener*(day: DealDay): Option[ClubId] =
  day.game.findListener(day.deal, day.display.countriesHear)

func place*(day: DealDay; bid: int): BidPlace = BidPlace(deal: day.number, bid: bid)

func clubName*(day: DealDay; club: ClubId): string = day.game.clubs[club].englishLongName

proc readDeal*(day: var DealDay) = day.deal = day.trade.deals[day.number]
  ## Look again after somebody else has changed it.

proc readAll*(day: var DealDay) =
  ## The same after something else may have changed too.
  day.trade.look
  day.readDeal

proc store*(day: DealDay) = day.trade.storeDeal(day.number, day.deal)

proc finish*(day: DealDay): bool {.discardable.} =
  ## Leave the bids behind that came to nothing. Returns whether the deal goes on.
  day.store
  day.trade.dropFinishedBids(day.number)

proc tell*(day: DealDay; team: ClubId; title, text: string) =
  day.display.tell(Message(team: team, title: title, text: text))

proc tellListener*(day: DealDay; title, text: string) =
  ## Tell the person who is interested in the player, if there is one.
  let listener = day.listener
  if listener.isSome: day.tell(listener.get, title, text)

proc announceStay*(day: DealDay; team: ClubId) =
  ## Tell a team that the player does not go.
  let name = day.player.fullName
  day.tell(team, tr("{player} Stays", player = day.player.secondName),
           if day.isReleased: tr("{player} stays on a free transfer.", player = name)
           else: tr("{player} stays at {club}.", player = name, club = day.clubName(day.seller)))

proc announceRejection*(day: DealDay; names: seq[string]) =
  ## Say that he wants to join none of the clubs that would have him.
  let news = trCount(names.len, "{player} has rejected the move to {clubs}.",
                     "{player} has rejected the moves to {clubs}.", player = day.player.fullName,
                     clubs = names.joinNames)
  let consequence = if day.isReleased: tr"He stays on a free transfer."
                    else: tr("He stays at {club}.", club = day.clubName(day.seller))
  day.tellListener(tr("{player} Rejects", player = day.player.secondName),
                   news & " " & consequence)
