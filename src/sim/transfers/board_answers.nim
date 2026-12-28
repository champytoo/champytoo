## What the boards of both clubs say about a transfer that all others agree to.

import ../random
import contracts, hindrances, market, worth

type BoardAnswer* = object
  view*: BoardView
  scolded*: Option[ClubId]
    ## The club whose board does not only object, but trusts its manager less from now on.
  lostConfidence*: int

func mind(market: Market; club: ClubId; loss: float; objection: BoardView): BoardAnswer =
  ## What a board says about a price that is so much too low, or too high. The better the club is,
  ## the more it can lose.
  let limit = limitLoss(market[club].pull)
  if loss <= limit: return BoardAnswer(view: agreed)
  BoardAnswer(view: objection,
              lostConfidence: countLostConfidence(loss - limit, limit,
                                                  overflowingTrust in market.kept),
              scolded: (if market[club].isLedByHuman: some(club) else: none(ClubId)))

func judgePrice(market: Market; deal: Deal; bid: Bid; random: var Random): BoardAnswer =
  ## Is the price fair to both?
  const (tooLittle, tooMuch) = (0.5, 2.0) # times what he is worth
  template player: untyped = market.game.players[deal.player]
  let seller = player.club.get
  let price = bid.cash + bid.exchangeWorth
  let worth = market.estimateWorth(deal.player, freeOnContractEnd, none(ClubId), random)
  result = BoardAnswer()
  if market[seller].isReal and player.hasWorkPermit and worth * tooLittle > price:
    result = market.mind(seller, worth - price, sellerObjects)
    if result.view != agreed: return
  if market[bid.club].isReal and worth * tooMuch < price:
    result = market.mind(bid.club, price - worth, buyerObjects)

func askBoards*(market: Market; place: BidPlace; random: var Random): BoardAnswer =
  ## What stands in the way of a bid. Nobody asks the boards for their opinion if the player can go
  ## anyway, if he is only lent, or if he stays with the same club.
  let deal = market.deals[place.deal]
  let bid = deal.bids[place.bid]
  template player: untyped = market.game.players[deal.player]
  result.view = market.askBoards(deal.player, bid.club, bid.cash, bid.exchanges.len)
  if result.view != agreed or player.isContractOver or bid.isForced or
      market.areTied(player.club.get, bid.club) or
      player.transferStatus == forLoan and bid.cash == 0: return
  result = market.judgePrice(deal, bid, random)
