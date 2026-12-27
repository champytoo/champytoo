## What clubs pay their players, and what it takes to let one go.

import std/math
import amounts, games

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
  wrapAround = 65536 ## the game keeps the loss in 16 bits

type
  BoardOpinion* = enum
    ## What the board says when a player is released.
    agreed, surprised, refused
  FreeTransfer* = object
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

func limitWage*(limit, demanded, funds: float; standing: int; priceLevel: float): float =
  ## The highest wage that a board allows for a player who demands one. The richer ones always allow
  ## what he wants.
  let isRich = funds >= (richStanding - float(standing)) * fundsPerStanding * priceLevel
  min(if isRich: max(demanded, limit) else: limit, demanded * mostTimesDemand)

func limitLoss*(standing: int; priceLevel: float): float =
  ## How much a club of this standing can lose with a player before its board minds.
  max(float(standing) * valuePerStanding - freeValue, leastLimit) * priceLevel

func countLostConfidence*(excess, limit: float): int =
  ## How much less a board trusts its manager who has lost so much more than the limit.
  let lost = int(excess * confidencePerLimit / limit)
  let kept = (lost + wrapAround div 2) mod wrapAround - wrapAround div 2
  max(kept, leastConfidenceLoss)

func judgeFreeTransfer*(player: Player; worth: float; standing: int;
                        priceLevel: float): FreeTransfer =
  ## What the board thinks of losing a player for nothing.
  let limit = limitLoss(standing, priceLevel)
  let unsurprising = limit * surprisingShare
  func lose(opinion: BoardOpinion; allowed: float): FreeTransfer =
    FreeTransfer(opinion: opinion,
                 lostConfidence: countLostConfidence((worth - allowed) / priceLevel, limit))
  if not player.hasWorkPermit: FreeTransfer(opinion: agreed)
  elif worth > limit: lose(refused, limit)
  elif worth > unsurprising: lose(surprised, unsurprising)
  else: FreeTransfer(opinion: agreed)
