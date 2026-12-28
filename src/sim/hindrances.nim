## What can keep a club from beginning talks about a player, before anybody is asked for an opinion.

import market, search

type
  Hindrance* = enum
    ## Why a club cannot begin talks about a player, or what others do about him already. The first
    ## that is true counts.
    nothingHinders, windowClosed, alreadyLoaned, sameDivision, tooManyLoans
    unusedHindrance
    hasOwnBid ## of the club
    isInExchange ## that the club is offered by another one
    replacesSame, isExchangedForSame ## somebody else is to take the same place in the team
    hasOthersBid
    isInOthersExchange
  BoardView* = enum
    ## What the boards of both clubs say about a transfer.
    agreed, sellerHasTooMany, buyerHasTooMany, tooLittleMoney, isInjured, noWorkPermit,
    sellerObjects, buyerObjects
  Approach* = object
    ## A club would like to have a player.
    player*: PlayerId
    buyer*: ClubId
    replaces*: Option[PlayerId] ## whose place he is to take
    isLoan*: bool

func toStanding*(hindrance: Hindrance): Standing =
  ## How it looks in a list of players.
  case hindrance
  of windowClosed: outOfReach
  of hasOwnBid: hasBid
  of nothingHinders, alreadyLoaned, sameDivision, tooManyLoans, unusedHindrance, isInExchange,
      replacesSame, isExchangedForSame, hasOthersBid, isInOthersExchange: ordinary

func findLoanHindrance(market: Market; approach: Approach): Hindrance =
  ## What the rules say against a loan. In England and Scotland nobody but a goalkeeper is lent to a
  ## club of the same division. With `skippedLoanLimit` there is no limit any more beyond it.
  const mostLoans = 5 ## in a season
  template player: untyped = market.game.players[approach.player]
  let (seller, buyer) = (market[player.club.get], market[approach.buyer])
  if player.isOnLoan: return alreadyLoaned
  if buyer.country == seller.country and seller.tier == buyer.tier and
      market.isEnglishOrScottish(seller.country) and player.positions[goalkeeper] == 0:
    return sameDivision
  let borrowed = market.club(approach.buyer).borrowedThisSeason
  let isLimit = if skippedLoanLimit in market.kept: borrowed == mostLoans
                else: borrowed >= mostLoans
  if isLimit: tooManyLoans else: nothingHinders

func listTalks(market: Market; approach: Approach; deal: Deal): set[Hindrance] =
  ## What one deal has to do with a player, or with the place that he is to take.
  let (id, buyer) = (approach.player, approach.buyer)
  template isPlaceTaken(other: Option[PlayerId]): bool =
    approach.replaces.isSome and other == approach.replaces
  result = {}
  if deal.player == id: result.incl hasOthersBid
  for bid in deal.bids:
    if deal.player == id and bid.club == buyer: result.incl hasOwnBid
    if isPlaceTaken(bid.replaces): result.incl replacesSame
    for exchange in bid.exchanges:
      if exchange.player == id:
        result.incl(if market.player(deal.player).club == some(buyer): isInExchange
                    else: isInOthersExchange)
      if isPlaceTaken(exchange.replaces): result.incl isExchangedForSame

func findHindrance*(market: Market; approach: Approach): Hindrance =
  ## The most important reason not to begin talks.
  if market.country(market[approach.buyer].country).bidInterval == 0: return windowClosed
  if approach.isLoan:
    let hindrance = market.findLoanHindrance(approach)
    if hindrance != nothingHinders: return hindrance
  var found: set[Hindrance]
  for deal in market.deals: found.incl market.listTalks(approach, deal)
  for hindrance in found: return hindrance
  nothingHinders

func lacksWorkPermit(market: Market; player: Player; buyer: ClubId): bool =
  ## Would the authorities refuse a player from outside the European Union? England and Scotland
  ## only take the well-known ones and those who already play there, and sometimes others.
  const (regular, chances, refusals) = (65, 5, 3)
  let (country, nation) = (market[buyer].country, player.nation)
  if country == nation or market.country(nation).isInEuropeanUnion or
      not market.isEnglishOrScottish(country): return false
  if market[player.club.get].country == country and player.settled >= regular: return false
  player.caps == 0 and player.callUp == notCalledUp and
    market[nation.get].fairStanding >= player.reputation and player.schedule mod chances < refusals

func askBoards*(market: Market; id: PlayerId; buyer: ClubId; price: float;
                exchanges = 0): BoardView =
  ## What stands in the way of a transfer at a price and for so many other players.
  const longInjury = 15 # days
  template player: untyped = market.game.players[id]
  let owner = player.club.get
  template seller: untyped = market.game.clubs[owner]
  template club: untyped = market.game.clubs[buyer]
  if seller.squadSize + seller.borrowed - 1 + exchanges > fullSquad: sellerHasTooMany
  elif club.squadSize + club.borrowed + 1 - exchanges > fullSquad: buyerHasTooMany
  elif price != 0 and market[buyer].funds < price: tooLittleMoney
  elif not market[buyer].isLedByHuman and player.daysInjured >= longInjury and
      not (club.isReserveTeam and seller.reserves == some(buyer)): isInjured
  elif market.lacksWorkPermit(player, buyer): noWorkPermit
  else: agreed
