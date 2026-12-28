## What the original gets wrong about the balance of matches, and the port does not. There is no
## original behind these games.
##
## Needs nothing of the original.

import std/[math, options, sequtils]
import sim/[contests, players, skills]
import made_up_contests, suites

proc findCondition(age: int; mistakes: set[OldMistake]): int =
  ## The condition of a whole team after a match, if all are of one age and have much stamina.
  var contest = newContest(mistakes)
  for shirt in 1 .. lineupSize:
    template player: untyped = contest.wearerOf(homeSide, shirt)
    player.born.year = contest.game.today.get.year - age
    player.attributes[stamina] = mostSkill
  let team = toSeq(1 .. lineupSize).mapIt(contest.clubOf(homeSide).shirts[it].wearer.get)
  contest.playToEnd
  team.mapIt(contest.game.players[it].condition).sum

suite "the balance of matches":
  test "tires the old more and the young less":
    const (young, grownUp, old) = (18, 26, 38)
    check findCondition(old, {}) < findCondition(grownUp, {})
    check findCondition(old, {}) < findCondition(old, {staminaByExperience})
    check findCondition(young, {}) > findCondition(young, {staminaByExperience})
