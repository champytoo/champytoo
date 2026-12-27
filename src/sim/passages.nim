## A passage of play: the man on the ball meets an opponent, and plays the ball or loses it. There
## are six of them in a minute.

import std/options
import contests, deliveries, duels, ideas, match_plans, pitch

export Ball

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
  result.strength = contest.random.draw(result.strength + ball.impetus)
  if ball.restart notin openPlay: return
  let opponent = contest.findDuelist(Call(
    side: ball.side.other, zone: ball.opponentZone, start: ball.start.seenByOpponent,
    task: taskOf(ball.delivery, giversOpponent), excluded: ball.marker, restart: ball.restart))
  result.opponent = opponent.shirt
  result.resistance = contest.random.draw(2 * opponent.strength)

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
