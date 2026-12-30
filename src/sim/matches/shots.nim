## Shots at the goal, and what becomes of them.

import std/options
import ../bugs
import contests, duels, pitch

type
  Shot* = object
    ## Somebody shoots at the goal of the other side.
    side*: MatchSide
    shirt*: int ## of the man who shoots
    passer*: Option[int] ## the shirt of the one he has the ball from
    beaten*: Option[int] ## that of the opponent whom he has got past
    attempt*: Attempt
    zone*: Zone ## where the ball came from
    restart*: Restart ## how this passage of play began
    difficulty*: int ## how close the duel was that he won, in percent
  Aim = object
    ## How good a shot is, and what there is against it.
    power, keeping, blocking: int
    keeper: int ## the shirt of the goalkeeper
    blocker: Option[int]
    height: Height

const
  atTheSpot = {penaltyKick, shootoutPenalty}
  tenths = 10 ## in which a shot is weighed against the goalkeeper

func neededPower(shot: Shot): int = shot.difficulty + 200
  ## What it takes to hit the goal.

func findGoalkeeper*(contest: Contest; side: MatchSide): int =
  ## The shirt of who stands in goal, or of who is nearest to it.
  var most = low(int)
  result = 0
  for shirt in contest.shirtsOnPitch(side):
    if contest.isInGoal(side, shirt): return shirt
    let near = presence(contest.clubOf(side).shirts[shirt].place, ownGoal,
                        leaningLeft in contest.kept)
    if near > most: (result, most) = (shirt, near)

func countKick(contest: var Contest; shot: Shot; isOnTarget: bool) =
  ## Count a shot for the man and for his team, unless the match is over already.
  if shot.restart == shootoutPenalty: return
  template team: untyped = contest.team(shot.side)
  inc team.appearances[shot.shirt].tallies[Deed.shots].tried
  if isOnTarget:
    inc team.appearances[shot.shirt].tallies[Deed.shots].done
    inc team.shotsOnTarget
  else: inc team.shotsOffTarget

proc giveCorner*(contest: var Contest; side: MatchSide) =
  inc contest.team(side).corners
  contest.report(Event(kind: setPieceGiven, side: side, given: cornerKick))

func findShooting(contest: Contest; shot: Shot): int =
  ## How good he is at this kind of shot.
  let task = if shot.restart in setPieces and shot.attempt == fromAfar: takeFreeKick
             elif shot.attempt == headed: headAtGoal
             else: takePenalty
  contest.skills[shot.side][shot.shirt][task]

func findPower(contest: var Contest; shot: Shot): int =
  ## How good the shot is: a good chance makes much more of it.
  let shooting = contest.findShooting(shot)
  let most = if shot.restart in atTheSpot: 9 * shooting div 2
             elif shot.restart == looseBall: shooting * (contest.random.below(3) + 2)
             elif shot.attempt == runThrough: shooting * (contest.random.below(2) + 3)
             else: shooting
  contest.random.upTo(most)

func findKeeping(contest: var Contest; shot: Shot; keeper: int): int =
  ## How good the goalkeeper is against it, less so if the ball comes back to him at once.
  let side = shot.side.other
  if contest.isGoalEmpty(side): return 0
  let share = if shot.restart == looseBall: contest.random.below(2) + 2 else: 1
  contest.random.upTo(contest.skills[side][keeper][keepGoal] div share)

proc takeAim(contest: var Contest; shot: Shot): Aim =
  ## Let somebody throw himself in front of the ball, and shoot.
  var blocker: Duelist
  if shot.restart notin atTheSpot:
    let zone = Zone(contest.random.below(2) + 2) # in front of his own goal
    blocker = contest.findDuelist(Call(side: shot.side.other, zone: zone, start: shot.zone,
                                       task: blockShot, excluded: shot.beaten,
                                       restart: shot.restart))
  result = Aim(keeper: contest.findGoalkeeper(shot.side.other), blocker: blocker.shirt)
  result.power = contest.findPower(shot)
  result.keeping = contest.findKeeping(shot, result.keeper)
  result.blocking = contest.random.upTo(blocker.strength div
                                        (if shot.attempt == runThrough: 10 else: 3))
  contest.report(Event(kind: shotTaken, side: shot.side, shirt: shot.shirt, other: result.keeper,
                       attempt: shot.attempt, zone: shot.zone, restart: shot.restart))
  result.height = contest.random.pick(Height)

proc blockShot(contest: var Contest; shot: Shot; aim: Aim; stopping: Stopping): Restart =
  ## Somebody is in the way. How does play go on?
  let side = shot.side.other
  contest.countSuccess(side, aim.blocker, interceptPass, isChance = true)
  contest.report(Event(kind: ballStopped, side: side, shirt: aim.blocker.get, stopping: stopping,
                       zone: shot.zone, restart: shot.restart, outcome: shot.restart))
  if not contest.random.isOneIn(2): ballLost
  elif contest.random.isOneIn(3): cornerKick
  else: looseBall

proc notePenalty(contest: var Contest; shot: Shot; inMatch, inShootout: IncidentKind) =
  if shot.restart in atTheSpot:
    contest.noteIncident(shot.side, shot.shirt,
                         if shot.restart == penaltyKick: inMatch else: inShootout)

proc endAttack(contest: var Contest; shot: Shot; isBehind: bool): Restart =
  ## The ball went out of play: for a goal kick, or for a corner if somebody has touched it.
  if not isBehind: return goalKick
  if shot.restart != shootoutPenalty: contest.giveCorner(shot.side)
  cornerKick

proc miss(contest: var Contest; shot: Shot; aim: Aim; distance: int): Restart =
  ## The shot goes wide by so much.
  contest.countKick(shot, isOnTarget = false)
  if aim.power < aim.blocking and not contest.random.isOneIn(2) and aim.blocker.isSome:
    return contest.blockShot(shot, aim, beforeTheGoal)
  let miss = case distance
             of low(int) .. 30: offTheFrame
             of 31 .. 60: (if shot.restart == shootoutPenalty: justOff else: deflected)
             of 61 .. 90: justOff
             of 91 .. 120: off
             else: farOff
  contest.report(Event(kind: shotMissed, side: shot.side, shirt: aim.keeper, height: aim.height,
                       miss: miss, restart: shot.restart))
  contest.notePenalty(shot, penaltyMissed, shootoutMiss)
  if miss == offTheFrame: playOn
  else: contest.endAttack(shot, isBehind = miss == deflected)

func judgeSave(margin, ease: int): Save =
  ## How a goalkeeper saves a shot that he is so much better than.
  if margin <= 50 * ease: parry
  elif margin <= 200 * ease: saveBehind
  elif margin <= 300 * ease: plainSave
  elif margin <= 400 * ease: easySave
  else: superbSave

proc save(contest: var Contest; shot: Shot; aim: Aim; margin, ease: int): Restart =
  let save = judgeSave(margin, ease)
  let side = shot.side.other
  if shot.restart != shootoutPenalty:
    template tally: untyped = contest.team(side).appearances[aim.keeper].tallies[saves]
    inc tally.tried
    tally.done += 1 + (5 - ord(save)) div 2
  contest.report(Event(kind: shotSaved, side: side, shirt: aim.keeper, height: aim.height,
                       save: save, restart: shot.restart))
  contest.notePenalty(shot, penaltyMissed, shootoutMiss)
  if save == parry: playOn else: contest.endAttack(shot, isBehind = save == saveBehind)

func judgeFinish(shot: Shot; margin: int): Finish =
  ## How a goal looks that was so much better than the goalkeeper.
  if shot.attempt == fromAfar: stunningFinish
  elif margin > 180: emphaticFinish
  elif margin < 25: touchedFinish
  elif margin < 49: cleanFinish
  else: plainFinish

proc disallow(contest: var Contest; shot: Shot; aim: Aim; margin: int): Restart =
  ## The referee has seen something. A penalty is taken again.
  let finish = if margin > 48: plainFinish else: shot.judgeFinish(margin)
  contest.report(Event(kind: goalScored, side: shot.side, shirt: aim.keeper, height: aim.height,
                       finish: finish, restart: shot.restart))
  contest.report(Event(kind: goalDisallowed, side: shot.side, restart: shot.restart))
  if shot.restart in atTheSpot: shot.restart else: goalKick

func isAssist(shot: Shot): bool =
  ## Has somebody else made the goal? It was no assist if it was not in open play.
  shot.passer.isSome and shot.passer != some(shot.shirt) and
    shot.restart notin {freeKick, cornerKick}

func countGoal(contest: var Contest; shot: Shot) =
  template team: untyped = contest.team(shot.side)
  inc team.goals
  inc team.appearances[shot.shirt].goals
  if shot.isAssist: inc team.appearances[shot.passer.get].assists

func blameKeeper(contest: var Contest; shot: Shot; aim: Aim) =
  ## A weak shot counts against the goalkeeper if it goes in. The original compares a number that is
  ## ten times too large, so that no shot is weak.
  const (veryWeak, weak) = (5, 100)
  if blamelessKeepers in contest.kept: return
  let strength = aim.power - shot.neededPower
  contest.team(shot.side.other).appearances[aim.keeper].tallies[saves].tried +=
    (if strength <= veryWeak: 2 elif strength < weak: 1 else: 0)

proc score(contest: var Contest; shot: Shot; aim: Aim; margin: int): Restart =
  if shot.restart == shootoutPenalty: inc contest.team(shot.side).score.shootout
  else:
    contest.countGoal(shot)
    contest.blameKeeper(shot, aim)
  contest.report(Event(kind: goalScored, side: shot.side, shirt: aim.keeper, height: aim.height,
                       finish: shot.judgeFinish(margin), restart: shot.restart))
  contest.noteIncident(shot.side, shot.shirt, case shot.restart
                                              of shootoutPenalty: shootoutGoal
                                              of penaltyKick: penaltyGoal
                                              else: goal)
  if shot.restart != shootoutPenalty and not contest.isOver:
    contest.report(Event(kind: kickOffEvent, side: shot.side.other, given: kickOffAfterGoal))
  kickOffAfterGoal

proc shoot*(contest: var Contest; shot: Shot): Restart =
  ## Shoot at the goal, and return how play goes on. After an answer of `playOn` the ball is loose
  ## in front of the goal; a penalty may have to be taken again.
  let aim = contest.takeAim(shot)
  let needed = shot.neededPower
  if aim.power < needed: return contest.miss(shot, aim, needed - aim.power)
  contest.countKick(shot, isOnTarget = true)
  if aim.power < aim.blocking and aim.blocker.isSome:
    return contest.blockShot(shot, aim, onTheLine)
  let ease = if shot.restart in atTheSpot: 20 else: 3 * shot.difficulty div 5 + 40
  let margin = tenths * aim.power - ease * aim.keeping
  if margin < 0: return contest.save(shot, aim, -margin, ease)
  let isDoubtful = shot.attempt notin {dribbledThrough, fromAfar}
  if isDoubtful and contest.random.isOneIn(if shot.restart in atTheSpot: 40 else: 20):
    return contest.disallow(shot, aim, margin)
  contest.score(shot, aim, margin)

func findPenaltyTaker*(contest: Contest; side: MatchSide; isShootout: bool;
                       others: set[1 .. shirtCount]): Option[int] =
  ## The shirt of who takes the next penalty, one of those who are named for it if he plays and is
  ## not among the others who had their turn. If there is none it is the best shooter.
  for shirt in contest.clubOf(side).penaltyTakers(isShootout):
    if contest.isOnPitch(side, shirt) and shirt notin others: return some(shirt)
  var most = low(int)
  result = none(int)
  for shirt in contest.shirtsOnPitch(side):
    if not isShootout and contest.isInGoal(side, shirt) or shirt in others: continue
    let shooting = contest.skills[side][shirt][takePenalty]
    if shooting > most: (result, most) = (some(shirt), shooting)
