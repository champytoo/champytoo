## How the computer's clubs look for new players on a day.
##
## Each club goes through the first few players of its shortlist, and makes a bid for the first one
## whom it can get. If there is nobody and nothing is going on, it makes a new list. Then all of
## them look at the players for whom others have made a bid.

import ../[calendar, random, teams]
import bids, hindrances, joining, market, selling, squad_planning, worth
export DecideBid, ReleasePlayer

type
  Outside* = object
    ## What others do while the clubs look for players.
    release*: ReleasePlayer
    decide*: DecideBid
  Round = enum
    ## Whom a club looks at first.
    whoIsOffered, whoIsNot, whoIsForLoan

const
  mostWishes = 5 ## that a club looks at in a day
  weekend = {sunday, saturday}

func countTalks(market: Market; club: ClubId; withOwnPlayers: bool): int =
  ## How many bids a club has made, and for how many of its players there are some.
  result = 0
  for deal in market.deals:
    if withOwnPlayers and market.player(deal.player).club == some(club): inc result
    for bid in deal.bids:
      if bid.club == club: inc result

func canShop(market: Market; club: ClubId): bool =
  ## May a computer's club look for players, and does it have the money and the time?
  let business = market[club]
  not market.club(club).isNational and not business.isLedByHuman and
    (business.funds > 0 or business.isPlayed) and
    market.country(business.country).bidInterval != 0 and
    market.countTalks(club, withOwnPlayers = false) < mostTalks

func findInterval(market: Market; id: ClubId): int =
  ## In how many days a club looks for players once: more often if it has too few.
  result = market.country(market[id].country).bidInterval
  if not market[id].isPlayed: return
  template club: untyped = market.game.clubs[id]
  let spare = club.squadSize - market.game.competitions[club.division.get].leastSquad
  if spare != 0: result = result * clamp(100 + 5 * spare, 75, 125) div 100

func shopsToday(market: Market; id: ClubId; random: var Random): bool =
  ## Is it a day on which a club looks for players?
  const (shortestInterval, dice, tooFewPlayers) = (3, 15, 16)
  let interval = market.findInterval(id)
  let days = max(interval, shortestInterval)
  template club: untyped = market.game.clubs[id]
  market.game.daysPlayed mod days == club.personality mod days or random.below(dice) > interval or
    market[id].isPlayed and club.squadSize < tooFewPlayers

func isTurnOf(player: Player; round: Round; month: int): bool =
  ## Is a player looked at in a round? Nobody is lent out in summer.
  const summer = 5 .. 7
  case round
  of whoIsOffered: player.transferStatus in {forSale, wantsToGo, released}
  of whoIsNot: player.transferStatus in {undecided, keptByClub}
  of whoIsForLoan: player.transferStatus == forLoan and month notin summer

func canGet(market: var Market; id: PlayerId; club: ClubId; random: var Random): bool =
  ## Would both clubs, the player and the authorities agree?
  let status = market.player(id).transferStatus
  let isLoan = status == forLoan
  if market.findRefusal(Enquiry(player: id, buyer: club, isLoan: isLoan), random).isSome or
      market.findReluctance(Invitation(player: id, buyer: club, isLoan: isLoan)).isSome:
    return false
  let price = if status in {forLoan, released}: 0.0
              else: market.estimateWorth(id, market.player(id).asked, some(club), random)
  market.askBoards(id, club, price) == agreed

func tryToGet(market: var Market; club: ClubId; wish: ShortlistPlace; expected: Hindrance;
              decide: DecideBid; random: var Random): bool =
  ## Make a bid for somebody if that is possible. `expected` says whether others have made one.
  let id = wish.player.get
  let isLoan = market.player(id).transferStatus == forLoan
  market.canGet(id, club, random) and
    market.findHindrance(Approach(player: id, buyer: club, replaces: wish.insteadOf,
                                  isLoan: isLoan)) == expected and
    market.makeBid(club, wish, decide, random)

func goShopping(market: var Market; club: ClubId; outside: Outside; random: var Random) =
  ## Let a club try to get somebody.
  for round in Round:
    for number in 0 ..< mostWishes:
      let wish = market.club(club).shortlist[number]
      if wish.player.isSome and
          market.player(wish.player.get).isTurnOf(round, market.today.month) and
          market.tryToGet(club, wish, nothingHinders, outside.decide, random): return
  if market.countTalks(club, withOwnPlayers = true) == 0:
    market.planSquad(club, everything, outside.release, random)

func joinTalks(market: var Market; number: int; club: ClubId; decide: DecideBid;
               random: var Random) =
  ## Let a club make a bid for a player whom others want too.
  let id = market.deals[number].player
  for place in 0 ..< mostWishes:
    let wish = market.club(club).shortlist[place]
    if wish.player == some(id) and market.tryToGet(club, wish, hasOthersBid, decide, random):
      return

func shopAround*(market: var Market; outside: Outside; random: var Random) =
  ## Let all of the computer's clubs look for players for a day.
  if market.game.weekday in weekend: return
  for club in market.game.clubs.ids:
    if market.canShop(club) and market.shopsToday(club, random):
      market.goShopping(club, outside, random)
  var number = 0
  while number < market.deals.len:
    for club in market.game.clubs.ids:
      template deal: untyped = market.deals[number]
      if deal.stage != clubDecides or deal.bids.len >= mostBids or
          market.player(deal.player).transferStatus == forLoan: break
      if market.canShop(club): market.joinTalks(number, club, outside.decide, random)
    inc number
