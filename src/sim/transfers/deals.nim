## Deals about players: what clubs offer for them, and how the talks go on from day to day.

import std/[math, options, sequtils]
import ../[games, random, teams]
import shortlists, transfers

export transfers

# --- Deals ---
# There is one deal for each player whom somebody wants, with the bids of up to five clubs. First
# his club decides about each bid, then he says with which clubs he talks, and at last he signs.

const
  mostBids* = 5 ## for one player
  mostTalks* = 5 ## that a club may have going on at the same time
  mostExchanges* = 3 ## players who are given for another

type
  DealStage* = enum
    clubDecides, playerDecides, playerSigns
  BidAnswer* = enum
    considered, accepted, refused
  BidState* = enum
    ## All but the active ones are taken out of the deal at the next occasion.
    active, dropped, settled, withdrawn
  Exchange* = object
    ## A player who is a part of the price.
    player*: PlayerId
    replaces*: Option[PlayerId] ## in whose place the other club wants him
    worth*: float ## that both clubs count him for
    contract*: Option[Contract] ## that the other club offers him, once the talks are that far
  Bid* = object
    ## What a club offers.
    club*: ClubId
    date*: Date
    kind*: TransferKind
    value*: float ## of money and players together
    isForced*: bool ## it was refused, but nothing can stop the player
    exchanges*: seq[Exchange]
    replaces*: Option[PlayerId] ## whose place he is to take; a person does not say
    eleven*: int ## for which one he is wanted: the first or the second
    answer*: Option[BidAnswer] ## of his club, once it has seen the bid
    contract*: Option[Contract] ## that the player is offered, once the talks are that far
    state*: BidState
  BidMoment* = enum
    ## When a club is asked about a bid.
    newBid, changedBid
    lastChance ## the time to think about it is over
  Deal* = object
    player*: PlayerId
    stage*: DealStage
    waits*: array[DealStage, int] ## the days until each of them is over
    isUrgent*: bool ## to be done before the deadline
    bids*: seq[Bid]
  BidPlace* = object
    ## Where a bid is among all deals.
    deal*, bid*: int

func dropFinishedBids*(deals: var seq[Deal]; number: int): bool =
  ## Take the bids that are not active any more out of a deal, and the deal away if none is left.
  ## Returns whether it goes on.
  deals[number].bids.keepItIf(it.state == active)
  result = deals[number].bids.len > 0
  if not result: deals.delete(number)

func dropRetired*(deals: var seq[Deal]; player: PlayerId) =
  ## Nobody can have a player who has retired: end the deal about him, and all bids that offer him
  ## for somebody else.
  for deal in deals.mitems:
    deal.bids.keepItIf(player notin it.exchanges.mapIt(it.player))
  deals.keepItIf(it.player != player and it.bids.len > 0)

const
  mostClubDays = 3 ## until his club decides
  mostExtraDays = 5 ## of thinking about a dear player

func exchangeWorth*(bid: Bid): float =
  ## What the players are worth whom a club offers.
  bid.exchanges.mapIt(it.worth).sum

func cash*(bid: Bid): float =
  ## The part of a bid that is money.
  max(0, bid.value - bid.exchangeWorth)

func listBidders*(deals: openArray[Deal]; player: PlayerId): seq[ClubId] =
  ## The clubs that have made an offer for a player.
  result = @[]
  for deal in deals:
    if deal.player == player:
      for bid in deal.bids: result.add bid.club

func highestBid*(deal: Deal): float =
  result = 0.0
  for bid in deal.bids: result = max(result, bid.value)

func openDeal*(player: PlayerId; worth: float; isByPerson: bool; random: var Random): Deal =
  ## A deal without a bid. The player thinks longer the more he is worth, and everybody does if it
  ## is a person who wants him.
  let (shortestWait, worthOfDay) = if isByPerson: (2, 500_000.0) else: (1, 1_000_000.0)
  let extraDays = int(min(worth / worthOfDay, mostExtraDays))
  result = Deal(player: player)
  result.waits[clubDecides] = shortestWait + random.below(mostClubDays - shortestWait + 1)
  result.waits[playerDecides] = shortestWait + random.below(extraDays + 1)
  result.waits[playerSigns] = shortestWait + random.below(extraDays div 2 + 1)

func openBid*(team: ClubId; kind: TransferKind; today: Date): Bid =
  ## What a person's team begins with.
  Bid(club: team, kind: kind, date: today, eleven: 1)

func findDeal*(deals: seq[Deal]; player: PlayerId): Option[int] =
  ## The deal about a player.
  for i, deal in deals:
    if deal.player == player: return some(i)
  none(int)

func findBid*(deals: seq[Deal]; player: PlayerId; club: ClubId): Option[BidPlace] =
  ## Where the bid of a club for a player is.
  let place = deals.findDeal(player)
  if place.isNone: return none(BidPlace)
  for i, bid in deals[place.get].bids:
    if bid.club == club: return some(BidPlace(deal: place.get, bid: i))
  none(BidPlace)

func isForPerson*(game: Game; deal: Deal): bool =
  ## Does a person decide about the bids, as they lead his club or the one whose reserves it is?
  let seller = game.players[deal.player].club.get
  game.isLedByHuman(seller) or game.isReservesOfHuman(seller)

func findFollower(game: Game; player: PlayerId; countriesHear: bool): Option[ClubId] =
  ## The team of a person that has a player on its shortlist. A country only counts if it is to hear
  ## of what happens to him.
  for id, club in game.clubs:
    if club.findOnShortlist(player).isSome and game.isLedByHuman(id) and
        (countriesHear or not club.isNational):
      return some(id)
  none(ClubId)

func isWantedByHuman*(game: Game; deal: Deal; countriesHear = true): bool =
  ## Has a person made a bid, or put the player on their shortlist?
  deal.bids.anyIt(game.isLedByHuman(it.club)) or
    game.findFollower(deal.player, countriesHear).isSome

func listWanted*(deals: seq[Deal]; club: ClubId): seq[PlayerId] =
  ## The players for whom a club has made a bid.
  result = @[]
  for deal in deals:
    for bid in deal.bids:
      if bid.club == club: result.add deal.player

# --- Deal days ---
# How a deal goes on from day to day.

const
  wagePoints = 20.0 ## that twice the wage is worth, or half of it costs, to a player
  mostLostPoints = 25.0
  mostWonPoints = 50.0

func isLastTransferDay(game: Game; club: ClubId): bool =
  ## Can players only today still come to the country of a club, or go?
  let nation = game.clubs[club].nation
  nation.isSome and game.clubs[nation.get].isLastTransferDay

func hasToEndToday*(game: Game; deal: Deal): bool =
  ## Is it the last day for it, in the country of his club or of one that wants him?
  let seller = game.players[deal.player].club.get
  seller notin game.waysOut and game.isLastTransferDay(seller) or
    deal.bids.anyIt(game.isLastTransferDay(it.club))

func isResting*(game: Game; deal: Deal): bool = game.weekday in weekend and not deal.isUrgent
  ## Does nothing happen today? Nobody does business on a weekend unless it is urgent.

func isDue*(deal: Deal; stage: DealStage): bool = deal.waits[stage] == 0 or deal.isUrgent
  ## Is the time to think about it over?

proc passDay*(deal: var Deal; stage: DealStage) =
  deal.waits[stage] = max(deal.waits[stage] - 1, 0)

func findListener*(game: Game; deal: Deal; countriesHear = true): Option[ClubId] =
  ## The team of a person who hears what comes of it: one that wants the player, his own, the one
  ## that has him on loan, or one that has him on its shortlist.
  template isHuman(club: Option[ClubId]): bool = club.isSome and game.isLedByHuman(club.get)
  template player: untyped = game.players[deal.player]
  for bid in deal.bids:
    if some(bid.club).isHuman: return some(bid.club)
  if player.club.isHuman: return player.club
  if player.isOnLoan and player.loanClub.isHuman: return player.loanClub
  game.findFollower(deal.player, countriesHear)

func weighWage*(old, offered: float): int =
  ## How much a player gains by another wage, in points like those for how good a club is.
  func points(more, less: float): float = more * wagePoints / max(less, 1) - wagePoints
  if old >= offered: -int(min(points(old, offered), mostLostPoints))
  else: int(min(points(offered, old), mostWonPoints))

func countTalks*(game: Game; deals: seq[Deal]; club: ClubId): int =
  ## About how many players a club is in talks, its own among them.
  result = 0
  for deal in deals:
    if game.players[deal.player].club == some(club): inc result
    result += deal.bids.countIt(it.club == club)
