## Cups as 95/96 and 96/97 held them. A season that one of them began goes on by these plans in an
## imported game, and the next one by those of 97/98.

import std/options
import ../countries/tournaments
import cup_plans

func seat(group, line: int): GroupSeat = GroupSeat(group: group, line: line)

func twoLegs(stage: RoundStage; first, second: SeasonDay; number: int;
             afterDraw = awayGoalsAndExtraTime): seq[PlannedRound] =
  @[planned(stage, first.day, first.month, noDecider, number + 1, firstLeg),
    planned(stage, second.day, second.month, afterDraw, number + 2, secondLeg)]

func withReplay(stage: RoundStage; first, second: SeasonDay; number: int): seq[PlannedRound] =
  @[planned(stage, first.day, first.month, replay, number + 2),
    planned(stage, second.day, second.month, extraTimeAndPenalties, number + 2, replayedMatch)]

const
  formerPlans* = [
    CupPlan(
      cup: championsLeague, teams: 24, isQuiet: true, singleRounds: never, lastRound: 12,
      entries: @[Entry(round: 0, teams: 8 .. 23), Entry(round: 2, teams: 0 .. 7)],
      groups: some(GroupPlan(size: 4, matches: 6, through: 2, firstRound: 2, draw: seedsApart)),
      firstKnockout: 8,
      knockoutOrder: @[seat(0, 0), seat(1, 1), seat(0, 1), seat(1, 0), seat(2, 0), seat(3, 1),
                       seat(2, 1), seat(3, 0)],
      rounds: twoLegs(preliminaryRound, on(9, 8), on(23, 8), 0) &
        plannedGroups([on(13, 9), on(27, 9), on(18, 10), on(1, 11), on(22, 11), on(6, 12)],
                      limit = 8) &
        twoLegs(quarterFinal, on(6, 3), on(20, 3), 8) &
        twoLegs(semiFinal, on(3, 4), on(17, 4), 10) &
        @[planned(final, 22, 5, extraTimeAndPenalties, 0, singleMatch, onFixedGround)]),
    CupPlan(
      cup: uefaCup, teams: 96, isQuiet: true, singleRounds: never, lastRound: 12,
      entries: @[Entry(round: 0, teams: 32 .. 95), Entry(round: 2, teams: 0 .. 31)],
      drawRule: seededLate, seededFrom: 2,
      rounds: twoLegs(preliminaryRound, on(8, 8), on(22, 8), 0) &
        twoLegs(firstRound, on(12, 9), on(26, 9), 2) &
        twoLegs(secondRound, on(17, 10), on(31, 10), 4) &
        twoLegs(thirdRound, on(21, 11), on(5, 12), 6) &
        twoLegs(quarterFinal, on(5, 3), on(19, 3), 8) &
        twoLegs(semiFinal, on(2, 4), on(16, 4), 10) & twoLegs(final, on(1, 5), on(15, 5), 12)),
    CupPlan(
      cup: englishLeagueCup, country: england, teams: 92, drawRule: withSeeds,
      divisions: @[englishPremier, englishFirst, englishSecond, englishThird],
      entries: @[Entry(round: 0, teams: 36 .. 91), Entry(round: 2, teams: 0 .. 35)],
      singleRounds: never, lastRound: 12,
      rounds: twoLegs(firstRound, on(16, 8), on(23, 8), 0, extraTimeAndAwayGoals) &
        twoLegs(secondRound, on(20, 9), on(4, 10), 2, extraTimeAndAwayGoals) &
        withReplay(thirdRound, on(25, 10), on(8, 11), 4) &
        withReplay(fourthRound, on(29, 11), on(20, 12), 6) &
        withReplay(quarterFinal, on(10, 1), on(24, 1), 8) &
        twoLegs(semiFinal, on(11, 2), on(21, 2), 10, extraTimeAndAwayGoals) &
        @[planned(final, 24, 3, extraTimeAndReplay, 0, singleMatch, inNationalStadium),
          planned(final, 3, 4, extraTimeAndPenalties, 0, replayedMatch, inNationalStadium)])]

func isFormer(plan: CupPlan; game: Game): bool =
  ## Was the season of the cup begun by this plan? Each has another number of rounds now.
  game.competitions[game.famous[plan.cup]].rounds.len == plan.rounds.len

func planNow*(game: Game; plan: CupPlan): CupPlan =
  ## The plan by which a cup goes on in this season.
  result = plan
  for former in formerPlans:
    if former.cup == plan.cup and former.isFormer(game): return former

# --- World Cup ---
# Its groups took 14 days, and 17 now. If an older program has drawn them, the matches after them
# are on the days that it had for them.

const
  formerKnockouts = @[
    Knockout(firstRound: 14,
             matches: @[(14, 2), (14, 1), (15, 0), (15, 5), (16, 9), (16, 8), (17, 7), (17, 6)]),
    Knockout(firstRound: 18, matches: @[(18, 0), (18, 4), (19, 3), (19, 1)]),
    Knockout(firstRound: 20, matches: @[(20, 1), (20, 0)], makesLosers: true),
    Knockout(firstRound: 21, matches: @[(22, 0)], thirdPlace: some((21, 2)))]
  formerRounds = 23

func planNow*(game: Game; plan: FinalsPlan): FinalsPlan =
  ## The same for a tournament.
  result = plan
  if plan.cup == worldCup and game.competitions[game.famous[worldCup]].rounds.len == formerRounds:
    result.knockouts = formerKnockouts

# --- Qualifiers ---
# 95/96 drew eight groups of European countries, and there are nine now. So more of those who are
# second in them have to go on, or there would be too few for the finals.

func planNow*(game: Game; plan: QualifierPlan): QualifierPlan =
  ## The same for qualifiers.
  const formerGroups = 8
  result = plan
  if game.competitions[game.famous[plan.cup]].groups != formerGroups: return
  result.groups.secondsCounted =
    if plan.cup == worldCupQualifiers: 4 # and four play for the last two places
    else: 1 # is out
