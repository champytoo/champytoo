## Where the ball comes down: who gets it there, and what comes of it.

import std/options
import contests, duels, fouls, ideas, own_goals, pitch, shots

type Duel* = object
  ## Two who are after the ball. Without an opponent there is no resistance.
  man*, opponent*: Option[int] ## their shirts
  strength*, resistance*: int
  reach: int ## how strong the opponent was before the distance counted

const
  noticed* = 40 ## less resistance than this is none
  looseImpetus = 200
  cornerPressure = 7
  lastThirdStart = Zone(17)
  nearlyWon = 93 ## percent of the resistance
  clearlyWon = 100 ## whoever takes the ball so well keeps it

func closeness(duel: Duel): int =
  ## How hard a duel was to win, in percent. It is more than 100 only for a penalty, if the man was
  ## fouled before he had won the ball. Then what was hopeless may count as easy.
  wrapByte(100 * duel.resistance div max(1, duel.strength))

func isAlone*(delivery: Delivery): bool = delivery in {dribble, shot}
  ## Does the man on the ball go on with it himself?

func isNearlyWon*(duel: Duel; zone: Zone): bool =
  ## Can the defender only just get the ball behind his goal?
  zone >= lastThirdStart and 100 * duel.strength div max(duel.resistance, 1) >= nearlyWon

proc drop*(contest: var Contest; ball: var Ball) =
  ## The ball is loose in front of the goal.
  ball.restart = looseBall
  ball.delivery = passToFeet
  ball.chance = goodChance
  let right = contest.random.below(2)
  ball.target = Zone(18 + right + 4 * contest.random.below(2))
  ball.impetus = looseImpetus

proc concedeCorner*(contest: var Contest; side: MatchSide) =
  contest.giveCorner(side)
  contest.match.pressure += cornerPressure

func countZone*(contest: var Contest; side: MatchSide; zone: Zone; isWon: bool) =
  ## Count for the map of the match where a side had the ball, or took it away.
  inc contest.team(side).zonesTried[zone]
  if isWon: inc contest.team(side).zonesWon[zone]
  else: inc contest.team(side).zonesDefended[zone]

proc reportStop*(contest: var Contest; ball: Ball; shirt: Option[int]; task: Task;
                outcome: Restart) =
  contest.report(Event(kind: ballStopped, side: ball.side.other, shirt: shirt.get, stopping: byDuty,
                       task: task, endsChance: ball.chance != noChance, zone: ball.start,
                       restart: ball.restart, outcome: outcome))

proc takePenalty*(contest: var Contest; side: MatchSide; duel: Duel): Restart =
  ## Somebody takes a penalty, again if he has to.
  const restarts = Zone(23)
  let taker = contest.findPenaltyTaker(side, isShootout = false, {})
  if taker.isNone: return kickOffAfterGoal
  result = penaltyKick
  while result == penaltyKick:
    result = contest.shoot(Shot(side: side, shirt: taker.get, attempt: passedTo, zone: restarts,
                                restart: penaltyKick, difficulty: duel.closeness))

proc checkFoul*(contest: var Contest; ball: Ball; duel: Duel; task: Task): Restart =
  ## Is there a foul between the two? Returns `playOn` if there is none.
  if duel.man.isNone or duel.opponent.isNone: return playOn
  contest.checkFoul(Tackle(side: ball.side, shirt: duel.man.get, opponent: duel.opponent.get,
                           task: task, zone: ball.zone, start: ball.start))

func findAttempt(ball: Ball): Attempt =
  ## How the man who has the ball now comes to shoot.
  case ball.delivery
  of dribble: dribbledThrough
  of shot: (if ball.chance == noChance: fromAfar else: givenAway)
  of passToFeet, headerToFeet: passedTo
  of passIntoSpace, headerIntoSpace: runThrough
  of highBall, flickOn: headed

func receptionTask(delivery: Delivery): Task =
  ## What the man has to do where the ball comes down.
  taskOf(delivery, if delivery.isAlone: giver else: receiver)

func defenseTask*(delivery: Delivery): Task =
  ## What his opponent there has to do.
  taskOf(delivery, if delivery.isAlone: giversOpponent else: receiversOpponent)

proc finish(contest: var Contest; ball: Ball; duel: Duel): Restart =
  ## The attack ends with a shot, or a defender puts the ball towards his own goal.
  let isSafe = ball.restart == looseBall or ball.delivery.isAlone or
    not contest.random.isOneIn(100)
  if isSafe:
    contest.shoot(Shot(side: ball.side, shirt: duel.man.get, passer: ball.passer,
                       beaten: duel.opponent, attempt: ball.findAttempt, zone: ball.start,
                       restart: ball.restart, difficulty: duel.closeness))
  elif ball.isMarkerInGoal: goalKick
  elif duel.opponent.isNone: kickOffAfterGoal
  else:
    contest.slip(Slip(side: ball.side, defender: duel.opponent.get, passer: ball.passer,
                      attempt: ball.findAttempt, zone: ball.start, restart: ball.restart))

proc meet(contest: var Contest; ball: var Ball; challenger: Option[int]): Duel =
  ## The ball comes down: who gets there of each side, and how strong are they? He who was with the
  ## man on the ball cannot be here too.
  proc call(contest: var Contest; side: MatchSide; zone, start: Zone; task: Task;
            excluded: Option[int]; restart: Restart): Duelist =
    contest.findDuelist(Call(side: side, zone: zone, start: start, task: task, excluded: excluded,
                             restart: restart))
  if ball.delivery != shot:
    ball.zone = ball.target
    ball.opponentZone = ball.target.seenByOpponent
  result = Duel(man: ball.holder, strength: ball.impetus)
  if not ball.delivery.isAlone:
    let man = contest.call(ball.side, ball.zone, ball.start, ball.delivery.receptionTask,
                           ball.holder, ball.restart)
    result.man = man.shirt
    result.strength = man.strength
  let opponent = contest.call(ball.side.other, ball.opponentZone, ball.start.seenByOpponent,
                              ball.delivery.defenseTask, challenger, ball.restart)
  result.opponent = opponent.shirt
  result.reach = opponent.strength
  if not ball.delivery.isAlone:
    let limit = if ball.restart == looseBall: 2 * result.strength
                else: result.strength + ball.impetus
    result.strength = contest.random.upTo(limit)
    result.reach = 2 * opponent.strength
  result.reach = contest.random.upTo(result.reach)
  result.resistance = distance(ball.start, ball.target) * result.reach div 100

proc stopAttack(contest: var Contest; ball: var Ball; duel: Duel): Restart =
  ## A defender gets the ball. In front of his goal the goalkeeper may lose it at once.
  const lastMoment = 5
  let side = ball.side.other
  contest.countZone(side, ball.opponentZone, isWon = false)
  ball.isMarkerInGoal = contest.isInGoal(side, duel.opponent.get)
  if not duel.isNearlyWon(ball.zone):
    result = ballLost
    ball.impetus = duel.reach
  elif not ball.isMarkerInGoal or contest.random.isOneIn(5) or ball.zone notin inFrontOfGoal or
      duel.resistance - duel.strength > lastMoment or
      ball.chance == noChance and not ball.delivery.isAlone: result = cornerKick
  else: result = looseBall
  contest.reportStop(ball, duel.opponent, ball.delivery.defenseTask, result)
  if result == cornerKick: contest.concedeCorner(ball.side)
  ball.holder = if result != looseBall and duel.resistance > clearlyWon: duel.opponent
                else: none(int)

proc countDuel(contest: var Contest; ball: Ball; duel: Duel) =
  ## Count for both who was better, if it was a duel at all.
  let (side, isChance) = (ball.side, ball.chance != noChance)
  let (attack, defense) = (ball.delivery.receptionTask, ball.delivery.defenseTask)
  if duel.strength > duel.reach:
    contest.countSuccess(side, duel.man, attack, isChance)
    if duel.reach > noticed: contest.countFailure(side.other, duel.opponent, defense, isChance)
  else:
    if duel.man.isSome: contest.countSuccess(side.other, duel.opponent, defense, isChance)
    contest.countFailure(side, duel.man, attack, isChance)

proc deliver*(contest: var Contest; ball: var Ball; challenger: Option[int]): Restart =
  ## Let the ball come down, and again as long as it is loose in front of the goal. Returns how play
  ## goes on.
  while true:
    let duel = contest.meet(ball, challenger)
    ball.marker = duel.opponent
    result = contest.checkFoul(ball, duel, if ball.delivery.isAlone: Task.shoot
                                           else: ball.delivery.receptionTask)
    if result == penaltyKick: return contest.takePenalty(ball.side, duel)
    if result != playOn: return
    let isReached = duel.man.isSome and duel.strength >= duel.resistance
    if isReached:
      (ball.passer, ball.holder) = (ball.holder, duel.man)
      contest.countZone(ball.side, ball.zone, isWon = true)
      ball.impetus = duel.strength
    elif duel.opponent.isSome: result = contest.stopAttack(ball, duel)
    if result != looseBall:
      contest.countDuel(ball, duel)
      if not isReached or ball.chance == noChance and ball.delivery != shot: return
      result = contest.finish(ball, duel)
      if result != playOn: return
    contest.drop(ball)
