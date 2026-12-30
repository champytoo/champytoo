## How contracts begin and end, and what the boards say about money.

import std/math
import ../[bugs, games, random]
import ../clubs/finances
import bids, market, wages, worth

# --- Contracts ---
# Signing one, what it takes to end one, and how much a board lets its club ask and pay.

const
  daysPerWeek = 7
  compensationShare = 0.5 ## of the wages until the end of a contract
  mostYears* = 8 ## that a contract can last

  # What a board lets a club ask and pay, times what a player is worth and what he demands.
  mostTimesWorth = 1.9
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

func takeTerms(player: var Player; contract: Contract) =
  player.wage = contract.wage
  player.contractEnds = contract.ends
  player.bonuses = contract.bonuses
  player.clauses = contract.clauses
  player.dueClauses = {} # those of the old contract
  player.daysOutOfContract = 0

func replaceContract*(player: var Player; contract: Contract) =
  ## Forget the one that he has now.
  player.takeTerms(contract)
  player.joined = contract.joined
  player.isContractOver = contract.isOver
  player.hasExtended = false

func sign*(player: var Player; contract: Contract; today: Date) =
  ## Let a contract that he was offered begin.
  player.takeTerms(contract)
  player.joined = some(today)
  player.isContractOver = false
  player.offer = none(Contract) # last, as the contract can be this one

func findCompensation*(player: Player; today: Date): float =
  ## What a club has to pay to end a contract now. While a game is set up, not all have an end.
  if player.contractEnds.isNone: return player.wage
  let weeks = ceil(today.daysUntil(player.contractEnds.get) / daysPerWeek)
  max(roundDown(weeks * player.wage * compensationShare), player.wage)

func limitPrice*(player: Player; worth: float): float =
  ## The highest price that a board lets its club ask for a player: the more he plays, the higher.
  let estimate = roundDown(worth)
  let tenths = 10 + max(0, player.settled) div 10
  roundDown(min(max(estimate, worth * float(tenths) * 0.1), estimate * mostTimesWorth))

func limitWage*(limit, demanded, funds: float; standing: int): float =
  ## The highest wage that a board allows for a player who demands one. The richer ones always allow
  ## what he wants.
  let isGenerous = funds >= standing.fundsToBeGenerous
  min(if isGenerous: max(demanded, limit) else: limit, demanded * mostTimesDemand)

func limitLoss(standing: int): float =
  ## How much a club of this standing can lose with a player before its board minds.
  max(float(standing) * valuePerStanding - freeValue, leastLimit)

func countLostConfidence*(excess, limit: float; kept: set[Bug]): int =
  ## How much less a board trusts its manager who has lost so much more than the limit. With
  ## `overflowingTrust` the largest losses cost as little as small ones.
  let lost = int(excess * confidencePerLimit / limit)
  max(if overflowingTrust in kept: wrapShort(lost) else: lost, leastConfidenceLoss)

func judgeFreeTransfer*(player: Player; worth: float; standing: int;
                        kept: set[Bug]): FreeTransfer =
  ## What the board thinks of losing a player for nothing.
  let limit = limitLoss(standing)
  let unsurprising = limit * surprisingShare
  func lose(opinion: BoardOpinion; allowed: float): FreeTransfer =
    FreeTransfer(opinion: opinion,
                 lostConfidence: countLostConfidence(worth - allowed, limit, kept))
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
                                                  market.kept),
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
