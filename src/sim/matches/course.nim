## The course of a match, passage by passage, from the first kick-off to the last penalty.

import std/options
import contests, deliveries, duels, ideas, match_plans, pitch, shots

export Ball

# --- Passages ---
# A passage of play: the man on the ball meets an opponent, and plays the ball or loses it. There
# are six of them in a minute.

const
  changesSides = {ballLost, kickOffAfterGoal, goalKick}
  attackingZones = Zone(17) .. high(Zone)

func findZone(contest: var Contest; ball: Ball): Zone =
  ## Where play goes on.
  const (leftCorner, rightCorner) = (Zone(21), Zone(24))
  case ball.restart
  of ballLost: ball.opponentZone
  of kickOff, kickOffAfterGoal: Zone(centerSpot + contest.random.below(2))
  of goalKick: ownGoal
  of cornerKick: (if ball.zone < Zone(23): leftCorner else: rightCorner)
  of playOn, freeKick, freeKickNearGoal, penaltyKick, shootoutPenalty, looseBall: ball.zone

proc placeBall(contest: var Contest; ball: var Ball) =
  ## Give the ball to who has it now, where he gets it.
  if ball.restart == kickOffAfterGoal:
    for side in MatchSide: contest.rearrange(side)
  if ball.restart in changesSides:
    ball.holder = none(int)
    ball.side = ball.side.other
  ball.zone = contest.findZone(ball)
  ball.opponentZone = if ball.zone == ownGoal: Zone(contest.random.below(8) + 9)
                      else: ball.zone.seenByOpponent
  if contest.isShown and ball.zone in attackingZones:
    contest.stage.notePressure(contest, ball.side)

proc challenge(contest: var Contest; ball: var Ball): Duel =
  ## The man on the ball makes up his mind, and an opponent goes for it if play was not stopped.
  let man = contest.findDuelist(Call(
    side: ball.side, zone: ball.zone, start: ball.start, task: taskOf(ball.delivery, giver),
    known: ball.holder, restart: ball.restart))
  ball.holder = man.shirt
  contest.match.pressure = max(1, contest.match.pressure div 2)
  result = Duel(man: man.shirt, strength: man.strength, resistance: -1)
  contest.decide(ball, result.strength)
  result.strength = contest.random.upTo(result.strength + ball.impetus)
  if ball.restart notin openPlay: return
  let opponent = contest.findDuelist(Call(
    side: ball.side.other, zone: ball.opponentZone, start: ball.start.seenByOpponent,
    task: taskOf(ball.delivery, giversOpponent), excluded: ball.marker, restart: ball.restart))
  result.opponent = opponent.shirt
  result.resistance = contest.random.upTo(2 * opponent.strength)

proc judgeMistake(ball: var Ball; duel: var Duel) =
  ## A defender who puts up no fight in front of his goal makes a chance for the others.
  const (none, weak) = (6, 100)
  if duel.opponent.isNone or duel.resistance >= noticed or duel.resistance > duel.strength or
      ball.target notin inFrontOfGoal: return
  ball.chance = if duel.man.isNone or duel.resistance < none and duel.strength < weak: blunder
                else: goodChance
  duel.strength *= 2

proc reportDelivery(contest: var Contest; ball: Ball) =
  contest.report(Event(kind: ballPlayed, side: ball.side, shirt: ball.holder.get(-1),
                       delivery: ball.delivery, chance: ball.chance,
                       zone: ball.start, target: ball.target, restart: ball.restart))

proc loseBall(contest: var Contest; ball: var Ball; duel: Duel): Restart =
  ## The opponent stops the man on the ball. The goalkeeper may only get his hands to it.
  let (side, isChance) = (ball.side.other, ball.chance != noChance)
  contest.countZone(side, ball.opponentZone, isWon = false)
  if ball.restart in openPlay:
    contest.countFailure(ball.side, duel.man, taskOf(ball.delivery, giver), isChance)
    contest.countSuccess(side, duel.opponent, taskOf(ball.delivery, giversOpponent), isChance)
  ball.impetus = duel.resistance
  if not duel.isNearlyWon(ball.zone): result = ballLost
  else:
    ball.isMarkerInGoal = contest.isInGoal(side, duel.opponent.get)
    result = if ball.isMarkerInGoal and not contest.random.isOneIn(2) and
                 (isChance or ball.delivery.isAlone): looseBall
             else: cornerKick
  contest.reportStop(ball, duel.opponent, ball.delivery.defenseTask, result)
  if result == cornerKick: contest.concedeCorner(ball.side)

proc keepBall(contest: var Contest; ball: var Ball; duel: Duel) =
  ## The man on the ball gets it away.
  let isChance = ball.chance != noChance
  contest.countZone(ball.side, ball.zone, isWon = true)
  if ball.restart == playOn or ball.restart == ballLost and duel.resistance > noticed:
    contest.countFailure(ball.side.other, duel.opponent, taskOf(ball.delivery, giversOpponent),
                         isChance)
  if ball.restart in openPlay:
    contest.countSuccess(ball.side, duel.man, taskOf(ball.delivery, giver), isChance)
  ball.impetus = duel.strength

proc playBall(contest: var Contest; ball: var Ball; duel: Duel): Restart =
  ## Nobody was fouled: see who wins the ball, and what comes of it.
  if ball.chance == blunder:
    contest.report(Event(kind: ballStopped, side: ball.side.other, shirt: duel.opponent.get,
                         stopping: byMistake, endsChance: true, zone: ball.zone,
                         restart: ball.restart, outcome: playOn))
  if ball.delivery != dribble: contest.reportDelivery(ball)
  if duel.strength < duel.resistance:
    let restart = contest.loseBall(ball, duel)
    if restart != looseBall: return restart
    contest.drop(ball)
  else: contest.keepBall(ball, duel)
  contest.deliver(ball, duel.opponent)

proc play*(contest: var Contest; ball: var Ball) =
  ## One passage of play.
  if contest.isShown:
    contest.stage.beginPassage(contest, isSetPiece = ball.restart in setPieces)
  contest.placeBall(ball)
  contest.choosePass(ball)
  var duel = contest.challenge(ball)
  ball.start = ball.zone
  judgeMistake(ball, duel)
  if ball.delivery == dribble: contest.reportDelivery(ball)
  let foul = if ball.restart in openPlay:
               contest.checkFoul(ball, duel, taskOf(ball.delivery, giver))
             else: playOn
  ball.restart = case foul
                 of playOn: contest.playBall(ball, duel)
                 of penaltyKick: contest.takePenalty(ball.side, duel)
                 else: foul

# --- Shootouts ---
# Penalties after a draw, five for each team and then one each until there is a winner.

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
  let first = contest.random.pick(MatchSide)
  for side in MatchSide: contest.team(side).score.shootout = 0
  if contest.isShown: contest.stage.beginShootout(contest)
  contest.findWinner(first)
  let isHome = contest.team(homeSide).score.shootout > contest.team(awaySide).score.shootout
  contest.match.decision = if isHome: homeByPenalties else: awayByPenalties
  contest.report(Event(kind: wonByPenalties, side: if isHome: homeSide else: awaySide))

# --- Course ---
# The course of a match, from the first kick-off to the last whistle.

const
  passagesInMinute* = 6
  lastMinutes: array[firstHalf .. secondExtraTime, int] = [45, 90, 105, 120]
  fullCondition = 10000

func winner(contest: Contest): MatchSide =
  if contest.team(homeSide).goals > contest.team(awaySide).goals: homeSide else: awaySide

proc beginPart(contest: var Contest) =
  ## The teams come out. A computer manager had time to think.
  contest.match.pressure = 1
  if contest.isShown: contest.stage.beginPart(contest)
  let moment = case contest.match.period
               of firstHalf, shootout: none(Moment)
               of secondHalf: some(atHalfTime)
               of firstExtraTime: some(beforeExtraTime)
               of secondExtraTime: some(atExtraHalfTime)
  if moment.isSome:
    for side in MatchSide: contest.react(side, moment.get)
    inc contest.match.minute
  if contest.isShown: contest.stage.beginPlay(contest)

proc endMinute(contest: var Contest; last: int) =
  ## The clock goes on. There is a new minute unless the referee ends this part of the match.
  inc contest.match.minute
  if contest.match.minute > contest.match.injuryTime + last: return
  if contest.isShown: contest.stage.beginMinute(contest)
  contest.thinkAhead

proc playPart(contest: var Contest; ball: var Ball) =
  ## Play until the last whistle of a part of the match, or until a goal ends it.
  let last = lastMinutes[contest.match.period]
  contest.report(Event(kind: kickOffEvent, side: ball.side, given: kickOff))
  var passage = 0
  while true:
    contest.play(ball)
    if contest.isShown: contest.stage.wait(contest, passage)
    passage = (passage + 1) mod passagesInMinute
    if passage == 0: contest.endMinute(last)
    if contest.isOver:
      contest.report(Event(kind: wonBySuddenDeath, side: contest.winner))
      contest.match.period = secondExtraTime
      return
    if contest.match.minute > contest.match.injuryTime + last: return

func rest(contest: var Contest) =
  ## Half time gives everybody back half of what he has lost.
  for side in MatchSide:
    for shirt in contest.shirtsOnPitch(side):
      template condition: untyped = contest.wearerOf(side, shirt).condition
      condition = (condition + fullCondition) div 2

proc countAwayGoals(contest: var Contest): bool =
  ## Do the goals away from home decide between two teams that are level after both legs?
  let (atOther, here) = (contest.team(homeSide).firstLegGoals, contest.team(awaySide).goals)
  result = contest.match.isLevel and atOther != here
  if not result: return
  contest.report(Event(kind: wonByAwayGoals, side: if atOther > here: homeSide else: awaySide))
  contest.match.decision = if atOther > here: homeByAwayGoals else: awayByAwayGoals

proc needsExtraTime(contest: var Contest): bool =
  ## Is it a draw after 90 minutes that has to be played out?
  contest.match.isLevel and
    (contest.match.rules.afterDraw in {extraTimeAndReplay, extraTimeAndPenalties, suddenDeath,
                                       extraTimeAndAwayGoals} or
     contest.match.rules.afterDraw == awayGoalsAndExtraTime and not contest.countAwayGoals)

proc decide(contest: var Contest; byPenalties, byAwayGoals: set[AfterDraw]) =
  ## The match is over. Find the winner of a draw if the rules want one.
  let rule = contest.match.rules.afterDraw
  if not contest.match.isLevel: return
  if rule in byPenalties or rule in byAwayGoals and not contest.countAwayGoals: contest.shootOut

proc noteScores(contest: var Contest) =
  ## Remember how many goals there were at the end of this part.
  for team in contest.match.teams.mitems:
    case contest.match.period
    of firstHalf: team.score.halfTime = team.goals
    of secondHalf: team.score.fullTime = team.goals
    of secondExtraTime: team.score.extraTime = team.goals
    of firstExtraTime, shootout: discard

proc endPart(contest: var Contest): bool =
  ## End a part of the match. Returns whether there is another one.
  let period = contest.match.period
  case period
  of firstHalf: contest.report(Event(kind: halfEnded))
  of firstExtraTime: contest.report(Event(kind: extraHalfEnded))
  of secondExtraTime: contest.report(Event(kind: matchEnded))
  of secondHalf, shootout: discard # it depends on the goals
  if period != secondExtraTime: contest.match.injuryTime = 0
  contest.match.minute = lastMinutes[period]
  contest.noteScores
  result = case period
           of firstHalf, firstExtraTime: true
           of secondHalf: contest.needsExtraTime
           of secondExtraTime, shootout: false
  if result:
    if period == secondHalf: contest.report(Event(kind: normalTimeEnded))
    if contest.isShown: contest.stage.takeBreak(contest)
    if period == firstHalf: contest.rest
  elif period == secondHalf:
    contest.report(Event(kind: matchEnded))
    contest.decide({penaltyShootout}, {awayGoalsAndPenalties})
  else:
    contest.decide({extraTimeAndPenalties, suddenDeath},
                   {awayGoalsAndExtraTime, extraTimeAndAwayGoals})

proc playMatch*(contest: var Contest) =
  ## Play a match whose teams are chosen.
  for side in MatchSide: contest.clubOf(side).matchPhase = duringMatch
  contest.match.minute = 1
  contest.match.period = firstHalf
  contest.match.injuryTime = 0
  let first = contest.random.pick(MatchSide)
  var ball = Ball(start: centerSpot)
  while true:
    contest.beginPart
    let kicksOff = if contest.match.period in {firstHalf, firstExtraTime}: first else: first.other
    ball = Ball(side: kicksOff, start: ball.start, isMarkerInGoal: ball.isMarkerInGoal,
                restart: kickOff)
    contest.playPart(ball)
    if not contest.endPart: break
    inc contest.match.period
  for side in MatchSide: contest.clubOf(side).matchPhase = beforeMatch
