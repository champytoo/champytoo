## What the tests of single rules ask about players on the transfer market of the invented game:
## what they are worth and want for some club, and what happens when they go there.

import std/[options, sequtils]
import sim/teams except Player
import sim/transfers/[joining, market, moves, selling, wages, worth]
import invented_worlds
from invented/made_up_names import between

type
  Question* = object
    ## What a club wants to know about a player.
    player*: PlayerId
    club*: ClubId
    worth*: WorthOf
    outlook*: Outlook
    isLoan*, isDesperate*, countsSettled*: bool
  Answers* = object
    worth*, wage*, wageLimit*: float
    contract*: Contract
    refusal*, reluctance*: int ## 0 for none
  MoveKind* = enum
    lent, returned, ## at once, from the club that has borrowed him
    released, sold
  PlannedMove* = object
    kind*: MoveKind
    move*: Move

const
  (noRefusal, noReluctance) = (0, 0)
  stayingPerMove = 3 ## as each move makes all clubs think again, which takes long

func pickClub(game: Game; chance: var Random): ClubId =
  ## Any that plays in a league.
  let clubs = game.clubs.ids.toSeq.filterIt(game.isReal(it) and not game.isNational(it))
  clubs[chance.below(clubs.len)]

func ask*(game: Game; id: PlayerId; chance: var Random): Question =
  Question(player: id, club: game.pickClub(chance), worth: WorthOf(chance.below(3)),
           outlook: Outlook(chance.below(2)), isLoan: chance.isOneIn(2),
           isDesperate: chance.isOneIn(3), countsSettled: chance.isOneIn(3))

func answer*(market: var Market; question: Question; random: var Random): Answers =
  ## What the port says to all of it.
  result = Answers()
  let (id, club) = (question.player, question.club)
  result.worth = market.estimateWorth(id, question.worth, some(club), random)
  result.wage = market.demandWage(id, club)
  result.wageLimit = market.limitWage(id, club, random)
  result.contract = market.demandContract(id, club, question.outlook)
  let refusal = market.findRefusal(Enquiry(player: id, buyer: club, isLoan: question.isLoan),
                                   random)
  let reluctance = market.findReluctance(Invitation(player: id, buyer: club,
    isLoan: question.isLoan, isDesperate: question.isDesperate,
    countsSettled: question.countsSettled))
  result.refusal = if refusal.isSome: ord(refusal.get) + 1 else: noRefusal
  result.reluctance = if reluctance.isSome: ord(reluctance.get) + 1 else: noReluctance

func note*(player: var Player; answers: Answers) =
  ## Write the answers where the comparison of two games looks, whatever is there otherwise.
  player.askingPrice = answers.worth
  player.refusedOffer = answers.wageLimit
  player.wage = answers.wage
  player.contractEnds = answers.contract.ends
  player.bonuses = answers.contract.bonuses
  player.clauses = answers.contract.clauses
  player.suitors = answers.refusal
  player.daysAfterLoan = answers.reluctance

func planMove*(game: Game; id: PlayerId; chance: var Random): Option[PlannedMove] =
  ## Where a player goes, if he can.
  result = none(PlannedMove)
  const (mostYears, wageStep, feeStep) = (4, 100, 10_000)
  let player {.cursor.} = game.players[id]
  let club = game.pickClub(chance)
  if chance.below(stayingPerMove + 1) != 0: return
  let kind = [lent, returned, released, sold, sold, sold][chance.below(6)]
  if player.isOnLoan or player.club.isNone or player.club == some(club): return
  if not game.isReal(player.club.get): return
  let transferKind = TransferKind(chance.below(ord(contractEnding) + 1))
  var move = Move(player: id, newClub: club)
  move.kind = if transferKind == onLoan: asPlayerManager else: transferKind
  if move.kind < onLoan: move.fee = float(feeStep * chance.below(500))
  move.isByTribunal = chance.isOneIn(5)
  let lastYear = game.today.get.year + chance.between(1, mostYears)
  move.contract = Contract(wage: float(wageStep * chance.below(300)),
                           joined: some(Date(day: 1, month: 7, year: game.today.get.year)),
                           ends: some(Date(day: 30, month: 6, year: lastYear)),
                           bonuses: {Bonus(chance.below(ord(high(Bonus)) + 1))},
                           clauses: {ReleaseClause(chance.below(ord(high(ReleaseClause)) + 1))})
  result = some(PlannedMove(kind: kind, move: move))

func carryOut*(market: var Market; plan: PlannedMove; books: Books; random: var Random) =
  let id = plan.move.player
  case plan.kind
  of lent, returned:
    market.lend(id, plan.move.newClub, books, random)
    if plan.kind == returned: market.endLoan(id, books)
  of released: market.release(id, market.game.freeTransfer.get, books)
  of sold: market.transfer(plan.move, books, random)
