## Penalties after a draw, five for each team and then one each until there is a winner.

import std/options
import contests, pitch, shots

type Shootout = object
  round: int ## from 1 on
  taken: array[MatchSide, int]
  shooters: array[MatchSide, set[1 .. shirtCount]] ## those who had their turn

const usualRounds = 5

func countMen(contest: Contest; side: MatchSide): int =
  result = 0
  for _ in contest.shirtsOnPitch(side): inc result

func isDecided(contest: Contest; shootout: Shootout): bool =
  ## Can one of the teams no longer be caught?
  template most(side: MatchSide): int =
    contest.team(side).score.shootout + max(shootout.round, usualRounds) - shootout.taken[side]
  most(homeSide) < contest.team(awaySide).score.shootout or
    most(awaySide) < contest.team(homeSide).score.shootout

proc takeTurn(contest: var Contest; shootout: var Shootout; side: MatchSide) =
  ## Nobody takes a second penalty before everybody had one.
  if shootout.taken[side] mod contest.countMen(side) == 0: shootout.shooters[side] = {}
  let shirt = contest.findPenaltyTaker(side, isShootout = true, shootout.shooters[side]).get
  shootout.shooters[side].incl shirt
  inc shootout.taken[side]
  var outcome = shootoutPenalty
  while outcome == shootoutPenalty:
    outcome = contest.shoot(Shot(side: side, shirt: shirt, attempt: passedTo, zone: centerSpot,
                                 restart: shootoutPenalty))

proc findWinner(contest: var Contest; first: MatchSide) =
  var shootout: Shootout
  while true:
    inc shootout.round
    for side in [first, first.other]:
      contest.takeTurn(shootout, side)
      if contest.isDecided(shootout): return

proc shootOut*(contest: var Contest) =
  ## Find the winner of a match with penalties.
  contest.match.period = Period.shootout
  contest.report(Event(kind: shootoutBegun))
  for side in MatchSide:
    if contest.isLedByHuman(side): contest.stage.askForPenaltyTakers(contest, side)
  let first = MatchSide(contest.random.below(2))
  for side in MatchSide: contest.team(side).score.shootout = 0
  if contest.isShown: contest.stage.beginShootout(contest)
  contest.findWinner(first)
  let isHome = contest.team(homeSide).score.shootout > contest.team(awaySide).score.shootout
  contest.match.decision = if isHome: homeByPenalties else: awayByPenalties
  contest.report(Event(kind: wonByPenalties, side: if isHome: homeSide else: awaySide))
