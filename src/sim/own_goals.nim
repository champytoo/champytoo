## A defender who gets to the ball first in front of his own goal, and nearly or really scores.

import std/options
import contests, pitch, shots

type Slip* = object
  side*: MatchSide ## the one that attacks
  defender*: int ## the shirt of the other side's man
  passer*: Option[int]
  attempt*: Attempt ## what the attacker would have done
  zone*: Zone
  restart*: Restart

const
  spread = 640
  offTarget = 320 ## the first half of the slips goes wide

func judgeMiss(slip: int): Miss =
  ## How far a slip goes wide. Most hit the post.
  case slip
  of low(int) .. 25: justOff
  of 26 .. 37: deflected
  else: offTheFrame

func judgeSave(margin: int): Save =
  if margin < 9: parry
  elif margin < 49: saveBehind
  elif margin < 97: plainSave
  elif margin < 129: easySave
  else: superbSave

proc missGoal(contest: var Contest; slip: Slip; keeper: int; height: Height; number: int):
             Restart =
  let miss = judgeMiss(number)
  contest.report(Event(kind: shotMissed, side: slip.side, shirt: keeper, height: height,
                       miss: miss, restart: slip.restart))
  if miss == offTheFrame: return playOn
  contest.giveCorner(slip.side)
  cornerKick

proc save(contest: var Contest; slip: Slip; keeper: int; height: Height; margin: int): Restart =
  let save = judgeSave(margin)
  let side = slip.side.other
  template tally: untyped = contest.team(side).appearances[keeper].tallies[saves]
  inc tally.tried
  tally.done += 1 + 4 - ord(save)
  contest.report(Event(kind: shotSaved, side: side, shirt: keeper, height: height, save: save,
                       restart: slip.restart))
  if save == parry: return playOn
  contest.giveCorner(slip.side)
  cornerKick

proc score(contest: var Contest; slip: Slip; keeper: int; height: Height; margin: int): Restart =
  ## It is a goal for the others, whose last man even gets an assist for it.
  const hardlyMissed = 17
  let isTouched = margin < hardlyMissed
  template team: untyped = contest.team(slip.side)
  inc team.goals
  if slip.passer.isSome and slip.restart notin {freeKick, cornerKick}:
    inc team.appearances[slip.passer.get].assists
  if not isTouched: inc contest.team(slip.side.other).appearances[keeper].tallies[saves].tried
  contest.report(Event(kind: goalScored, side: slip.side, shirt: keeper, height: height,
                       finish: (if isTouched: touchedFinish else: cleanFinish), isOwnGoal: true,
                       restart: slip.restart))
  contest.noteIncident(slip.side, slip.defender, goalByOpponent)
  contest.report(Event(kind: kickOffEvent, side: slip.side.other, given: kickOffAfterGoal))
  kickOffAfterGoal

proc slip*(contest: var Contest; slip: Slip): Restart =
  ## Let the defender play the ball, and return how play goes on. After an answer of `playOn` it is
  ## loose in front of the goal.
  let side = slip.side.other
  let keeper = contest.findGoalkeeper(side)
  let number = contest.random.below(spread)
  let keeping = contest.random.upTo(contest.skills[side][keeper][keepGoal])
  contest.report(Event(kind: ownGoalNear, side: side, shirt: slip.defender, other: keeper,
                       attempt: slip.attempt, zone: slip.zone, restart: slip.restart))
  let height = Height(contest.random.below(3))
  if number < offTarget: contest.missGoal(slip, keeper, height, number)
  elif number < 2 * keeping: contest.save(slip, keeper, height, 2 * keeping - number)
  else: contest.score(slip, keeper, height, number - 2 * keeping)
