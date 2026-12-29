## What clubs pay their players, what it takes to let one go, and what the boards say.

import std/math
import ../[games, random]
import ../clubs/finances
import bids, market, worth

# --- Contracts ---
# What clubs pay their players, and what it takes to let one go.

const
  daysPerWeek = 7
  compensationShare = 0.5 ## of the wages until the end of a contract
  mostYears* = 8 ## that a contract can last

  # What a board lets a team pay to keep its players.
  richStanding = 340.0 ## a team that is worse needs more money to be generous
  fundsPerStanding = 100_000.0
  mostTimesDemand = 2.0

  # When a board minds that a player goes for nothing.
  valuePerStanding = 15_000.0
  freeValue = 1_000_000.0
  leastLimit = 100_000.0
  surprisingShare = 0.2 ## of the limit
  confidencePerLimit = 1200.0 ## lost for each time that the limit is lost
  leastConfidenceLoss = 1000

type
  BoardOpinion* = enum
    ## What the board says when a player is released.
    agreed, surprised, refused
  FreeTransfer = object
    opinion*: BoardOpinion
    lostConfidence*: int

func contract*(player: Player): Contract =
  ## The one that he has now.
  Contract(wage: player.wage, joined: player.joined, ends: player.contractEnds,
           bonuses: player.bonuses, clauses: player.clauses, isOver: player.isContractOver)

func replaceContract*(player: var Player; contract: Contract) =
  ## Forget the one that he has now.
  player.wage = contract.wage
  player.joined = contract.joined
  player.contractEnds = contract.ends
  player.bonuses = contract.bonuses
  player.clauses = contract.clauses
  player.dueClauses = {}
  player.isContractOver = contract.isOver
  player.daysOutOfContract = 0
  player.hasExtended = false

func sign*(player: var Player; contract: Contract; today: Date) =
  ## Let a contract that he was offered begin.
  player.wage = contract.wage
  player.joined = some(today)
  player.contractEnds = contract.ends
  player.bonuses = contract.bonuses
  player.clauses = contract.clauses
  player.dueClauses = {} # those of the old contract
  player.isContractOver = false
  player.daysOutOfContract = 0
  player.offer = none(Contract) # last, as the contract can be this one

func findCompensation*(player: Player; today: Date): float =
  ## What a club has to pay to end a contract now. While a game is set up, not all have an end.
  if player.contractEnds.isNone: return player.wage
  let weeks = ceil(today.daysUntil(player.contractEnds.get) / daysPerWeek)
  max(roundDown(weeks * player.wage * compensationShare), player.wage)

func limitPrice*(player: Player; worth: float): float =
  ## The highest price that a board lets its club ask for a player.
  let estimate = roundDown(worth)
  let settled = 10 + max(0, player.settled) div 10
  roundDown(min(max(estimate, worth * float(settled) * 0.1), estimate * 1.9))

func limitWage*(limit, demanded, funds: float; standing: int): float =
  ## The highest wage that a board allows for a player who demands one. The richer ones always allow
  ## what he wants.
  let isRich = funds >= (richStanding - float(standing)) * fundsPerStanding
  min(if isRich: max(demanded, limit) else: limit, demanded * mostTimesDemand)

func limitLoss(standing: int): float =
  ## How much a club of this standing can lose with a player before its board minds.
  max(float(standing) * valuePerStanding - freeValue, leastLimit)

func countLostConfidence*(excess, limit: float; overflows: bool): int =
  ## How much less a board trusts its manager who has lost so much more than the limit. If the
  ## number `overflows`, the largest losses cost as little as small ones.
  let lost = int(excess * confidencePerLimit / limit)
  max(if overflows: wrapShort(lost) else: lost, leastConfidenceLoss)

func judgeFreeTransfer*(player: Player; worth: float; standing: int;
                        overflows: bool): FreeTransfer =
  ## What the board thinks of losing a player for nothing. For `overflows` see above.
  let limit = limitLoss(standing)
  let unsurprising = limit * surprisingShare
  func lose(opinion: BoardOpinion; allowed: float): FreeTransfer =
    FreeTransfer(opinion: opinion,
                 lostConfidence: countLostConfidence(worth - allowed, limit, overflows))
  if not player.hasWorkPermit: FreeTransfer(opinion: agreed)
  elif worth > limit: lose(refused, limit)
  elif worth > unsurprising: lose(surprised, unsurprising)
  else: FreeTransfer(opinion: agreed)

# --- Board answers ---
# What the boards of both clubs say about a transfer that all others agree to.

type BoardAnswer = object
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
