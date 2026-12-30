## What the original gets wrong in matches, and ChampyToo does not. There is no original behind
## these games.

import std/[math, options, sequtils]
import helpers/[invented_worlds, suites]
import sim/[players, teams]
import sim/matches/[deliveries, duels, fouls, match_tasks, pitch, shots, team_sheets]
import sim/players/skills
import sim/teams/formations
import sim/matches/[contests, match_ratings]

# --- Balance ---

const
  tries = 1000
  midfield = 13 ## a place
  inFront = Zone(22) ## of the goal

proc findCondition(age: int; kept: set[Bug]): int =
  ## The condition of a whole team after a match, if all are of one age and have much stamina.
  var contest = newContest(kept)
  for shirt in 1 .. lineupSize:
    template player: untyped = contest.wearerOf(homeSide, shirt)
    player.born.year = contest.game.today.get.year - age
    player.attributes[stamina] = mostSkill
  let team = toSeq(1 .. lineupSize).mapIt(contest.clubOf(homeSide).shirts[it].wearer.get)
  contest.playToEnd
  team.mapIt(contest.game.players[it].condition).sum

proc countBlame(kept: set[Bug]): int =
  ## What counts against the goalkeeper after many shots, besides those that he has saved.
  var contest = newContest(kept)
  for _ in 1 .. tries:
    discard contest.shoot(Shot(side: homeSide, shirt: lineupSize, attempt: fromAfar,
                               zone: centerSpot, restart: playOn))
  check contest.team(homeSide).goals > 0
  let tally = contest.team(awaySide).appearances[contest.findGoalkeeper(awaySide)].tallies[saves]
  tally.tried - contest.team(homeSide).appearances[lineupSize].tallies[Deed.shots].done

proc judgeKeeper(shots: int; kept: set[Bug]): int =
  ## What a goalkeeper gets, in thousandths of a rating, if he has held all of so many shots.
  var contest = newContest(kept)
  let keeper = contest.findGoalkeeper(awaySide)
  contest.team(homeSide).shotsOnTarget = shots
  contest.team(awaySide).appearances[keeper].tallies[saves] = Tally(tried: shots, done: shots)
  contest.rateEverybody(isFinal = false)
  contest.team(awaySide).appearances[keeper].ratingPoints

proc countChances(zone: Zone; kept: set[Bug]): int =
  ## How often a foul here gives a free kick near the goal.
  var contest = newContest(kept)
  contest.wearerOf(awaySide, lineupSize).attributes[dirtiness] = mostSkill
  result = 0
  for _ in 1 .. 20 * tries:
    let restart = contest.checkFoul(Tackle(side: homeSide, shirt: lineupSize, opponent: lineupSize,
                                           task: dribblePast, zone: zone, start: centerSpot))
    if restart == freeKickNearGoal: inc result
    for appearance in contest.match.teams[awaySide].appearances.mitems:
      appearance = Appearance(status: appearance.status)

proc countPenaltyGoals(resistance: int; kept: set[Bug]): int =
  ## How many penalties go in after a foul against somebody who met so much resistance.
  let duel = Duel(strength: 100, resistance: resistance)
  var contest = newContest(kept)
  for _ in 1 .. tries: discard contest.takePenalty(homeSide, duel)
  contest.team(homeSide).goals

proc steadyEveryone(contest: var Contest; leader: int) =
  ## Make everybody at home so unsteady that only a leader helps, who wears this shirt.
  for shirt in 1 .. lineupSize:
    template player: untyped = contest.wearerOf(homeSide, shirt)
    (player.attributes[consistency], player.attributes[influence]) = (1, 1)
    (player.ability, player.potential) = (100, 200)
  contest.wearerOf(homeSide, leader).attributes[influence] = mostSkill

proc measureTeam(leader: int; kept: set[Bug]): int =
  ## How good the first shirts are on many days, with a leader who wears this one.
  var contest = newContest(kept)
  contest.steadyEveryone(leader)
  result = 0
  for _ in 1 .. tries div 4:
    contest.prepare(homeSide)
    for shirt in 1 .. 5: result += contest.team(homeSide).appearances[shirt].ownLevel

proc countHeaders(skill: int; kept: set[Bug]): int =
  ## How often a man without a run gets to a high ball before all others, if he heads so well.
  const target = 9
  var contest = newContest(kept)
  for shirt in contest.clubOf(homeSide).shirts.mitems: shirt.run = shirt.place
  for shirt in 1 .. lineupSize: contest.wearerOf(homeSide, shirt).attributes[heading] = 10
  contest.wearerOf(homeSide, target).attributes[heading] = skill
  result = 0
  for _ in 1 .. tries:
    let duelist = contest.findDuelist(Call(side: homeSide, zone: inFront, start: centerSpot,
                                           task: receiveHighBall, restart: playOn))
    if duelist.shirt == some(target): inc result

proc countGoalsPast(leavesGoal: bool; kept: set[Bug]): int =
  ## The goals of many shots, if the goalkeeper stays where he is or plays in midfield. There is
  ## another one on the bench.
  var contest = newContest(kept)
  let keeper = contest.findGoalkeeper(awaySide)
  if leavesGoal: contest.clubOf(awaySide).shirts[keeper].place = midfield
  contest.prepare(awaySide)
  for _ in 1 .. tries:
    discard contest.shoot(Shot(side: homeSide, shirt: lineupSize, attempt: fromAfar,
                               zone: centerSpot, restart: playOn))
  contest.team(homeSide).goals

func countStrangers(game: Game; kept: set[Bug]): int =
  ## How many first teams of countries think that their own players are from elsewhere?
  result = 0
  for id, team in game.clubs:
    if not game.isNational(id) or team.isUnder21: continue
    if game.isFromElsewhere(id, Player(nation: some(id)), kept): inc result

suite "the balance of matches":
  test "tires the old more and the young less":
    const (young, grownUp, old) = (18, 26, 38)
    check findCondition(old, {}) < findCondition(grownUp, {})
    check findCondition(old, {}) < findCondition(old, {staminaByExperience})
    check findCondition(young, {}) > findCondition(young, {staminaByExperience})

  test "blames the goalkeeper for a weak shot that goes in":
    check countBlame({}) > countBlame({blamelessKeepers})

  test "rates a goalkeeper as well after a quiet match as after a few saves":
    const (few, tenth) = (4, 100)
    for shots in 0 ..< few: check abs(judgeKeeper(shots, {}) - judgeKeeper(few, {})) < 3 * tenth
    check judgeKeeper(0, {idleKeepers}) < judgeKeeper(few, {idleKeepers}) - 10 * tenth
    check judgeKeeper(3 * few, {}) > judgeKeeper(few, {}) + 5 * tenth

  test "lets somebody shoot with a free kick from both sides":
    const (left, right) = (Zone(18), Zone(19))
    check countChances(left, {}) > 0
    check countChances(right, {}) > 0
    check countChances(right, {oneSidedFreeKicks}) == 0

  test "lets no penalty depend on what came before the foul":
    const (even, hopeless, wrapped) = (100, 127, 200) ## in percent of the strength
    check countPenaltyGoals(even, {}) == countPenaltyGoals(hopeless, {})
    let goals = [even, hopeless, wrapped].mapIt(
      countPenaltyGoals(it, {penaltiesByDuel}))
    check goals[0] > goals[1] and goals[2] > goals[1]

  test "lets a leader steady everybody, whatever number he has":
    const (first, last) = (1, lineupSize)
    let all = {leaderByNumber}
    check measureTeam(last, {}) > measureTeam(last, all)
    check measureTeam(first, {}) == measureTeam(first, all)

  test "lets good headers win high balls also where they stand":
    const (poor, good) = (1, mostSkill)
    check countHeaders(good, {}) > countHeaders(poor, {})
    check countHeaders(good, {headersOnTheRun}) ==
      countHeaders(poor, {headersOnTheRun})

  test "notices when nobody is in goal":
    let usual = countGoalsPast(leavesGoal = false, {})
    check countGoalsPast(leavesGoal = true, {}) > 2 * usual
    check countGoalsPast(leavesGoal = true, {unnoticedEmptyGoal}) < 2 * usual

  test "lets players feel at home in the team of their country":
    let contest = newContest({})
    check contest.game.countStrangers({}) == 0
    check contest.game.countStrangers({strangersAtHome}) > 0

# --- The pitch ---
# The pitch is the same for the men at the left and at the right, which it is not in the original.

const
  (leftBack, rightBack, goalkeeper) = (1, 5, goalPlace)
  (leftAttacker, rightAttacker) = (26, 30)
  lines = 6

func mirror(place: int): int =
  ## The same place on the other side of the pitch.
  if place == goalPlace: goalPlace else: place + lineWidth + 1 - 2 * ((place - 1) mod lineWidth + 1)

suite "the two sides of the pitch":
  test "are equally near to the own goal":
    for place in 1 .. lines * lineWidth:
      check presence(place, ownGoal, leansLeft = false) ==
        presence(place.mirror, ownGoal, leansLeft = false)
      check presence(place, ownGoal, leansLeft = false) <
        presence(goalkeeper, ownGoal, leansLeft = false)
    check presence(leftBack, ownGoal, leansLeft = true) >
      2 * presence(rightBack, ownGoal, leansLeft = true)

  test "are equally tiring to run on":
    for place in 0 .. lines * lineWidth:
      for run in 0 .. lines * lineWidth:
        check runLength(place, run, leansLeft = false) ==
          runLength(place.mirror, run.mirror, leansLeft = false)
    check runLength(leftAttacker, leftAttacker + 1, leansLeft = true) >
      runLength(rightAttacker, rightAttacker - 1, leansLeft = true)
