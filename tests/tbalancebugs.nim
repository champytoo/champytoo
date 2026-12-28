## What the original gets wrong about the balance of matches, and the port does not. There is no
## original behind these games.
##
## Needs nothing of the original.

import std/[math, options, sequtils]
import sim/[players, teams]
import sim/matches/[contests, fouls, pitch, shots]
import sim/players/skills
import made_up_contests, suites

const tries = 1000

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

proc countBlame(mistakes: set[OldMistake]): int =
  ## What counts against the goalkeeper after many shots, besides those that he has saved.
  var contest = newContest(mistakes)
  for _ in 1 .. tries:
    discard contest.shoot(Shot(side: homeSide, shirt: lineupSize, attempt: fromAfar,
                               zone: centerSpot, restart: playOn))
  check contest.team(homeSide).goals > 0
  let tally = contest.team(awaySide).appearances[contest.findGoalkeeper(awaySide)].tallies[saves]
  tally.tried - contest.team(homeSide).appearances[lineupSize].tallies[Deed.shots].done

proc countChances(zone: Zone; mistakes: set[OldMistake]): int =
  ## How often a foul here gives a free kick near the goal.
  var contest = newContest(mistakes)
  contest.wearerOf(awaySide, lineupSize).attributes[dirtiness] = mostSkill
  result = 0
  for _ in 1 .. 20 * tries:
    let restart = contest.checkFoul(Tackle(side: homeSide, shirt: lineupSize, opponent: lineupSize,
                                           task: dribblePast, zone: zone, start: centerSpot))
    if restart == freeKickNearGoal: inc result
    for appearance in contest.match.teams[awaySide].appearances.mitems:
      appearance = Appearance(status: appearance.status)

func countStrangers(game: Game; strangersAtHome: bool): int =
  ## How many first teams of countries think that their own players are from elsewhere?
  result = 0
  for id, team in game.clubs:
    if not game.isNational(id) or team.isUnder21: continue
    if game.isFromElsewhere(id, Player(nation: some(id)), strangersAtHome): inc result

suite "the balance of matches":
  test "tires the old more and the young less":
    const (young, grownUp, old) = (18, 26, 38)
    check findCondition(old, {}) < findCondition(grownUp, {})
    check findCondition(old, {}) < findCondition(old, {staminaByExperience})
    check findCondition(young, {}) > findCondition(young, {staminaByExperience})

  test "blames the goalkeeper for a weak shot that goes in":
    check countBlame({}) > countBlame({blamelessKeepers})

  test "lets somebody shoot with a free kick from both sides":
    const (left, right) = (Zone(18), Zone(19))
    check countChances(left, {}) > 0
    check countChances(right, {}) > 0
    check countChances(right, {oneSidedFreeKicks}) == 0

  test "lets players feel at home in the team of their country":
    let contest = newContest({})
    check contest.game.countStrangers(strangersAtHome = false) == 0
    check contest.game.countStrangers(strangersAtHome = true) > 0
