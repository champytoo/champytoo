## The knockout cups of England and Scotland.

import std/options
import cup_plans

const
  allScottish = @[scottishPremier, scottishFirst, scottishSecond, scottishThird]

  faCupPlan* = CupPlan(
    cup: faCup, country: england, isFilledUp: true, teams: 118, start: some(on(1, 10)),
    divisions: @[englishPremier, englishFirst, englishSecond, englishThird],
    entries: @[Entry(round: 0, teams: 46 .. 117),
               Entry(round: 4, teams: 0 .. 45)],
    breaks: @[LeagueBreak(rounds: 0 .. 3, divisions: @[englishSecond, englishThird]),
              LeagueBreak(rounds: 4 .. 7, divisions: @[englishPremier, englishFirst])],
    singleRounds: never, lastRound: 14,
    rounds: @[
      planned(firstRound, 8, 11, replay, 2),
      planned(firstRound, 19, 11, extraTimeAndPenalties, 2, replayedMatch),
      planned(secondRound, 29, 11, replay, 4),
      planned(secondRound, 10, 12, extraTimeAndPenalties, 4, replayedMatch),
      planned(thirdRound, 3, 1, replay, 6),
      planned(thirdRound, 14, 1, extraTimeAndPenalties, 6, replayedMatch),
      planned(fourthRound, 24, 1, replay, 8),
      planned(fourthRound, 4, 2, extraTimeAndPenalties, 8, replayedMatch),
      planned(fifthRound, 14, 2, replay, 10),
      planned(fifthRound, 25, 2, extraTimeAndPenalties, 10, replayedMatch),
      planned(quarterFinal, 6, 3, replay, 12),
      planned(quarterFinal, 17, 3, extraTimeAndPenalties, 12, replayedMatch),
      planned(semiFinal, 4, 4, extraTimeAndReplay, 14, singleMatch, onNeutralGround),
      planned(semiFinal, 7, 4, extraTimeAndPenalties, 14, replayedMatch, onNeutralGround),
      planned(final, 15, 5, extraTimeAndReplay, 0, singleMatch, inNationalStadium),
      planned(final, 20, 5, extraTimeAndPenalties, 0, replayedMatch, inNationalStadium)])

  scottishCupPlan* = CupPlan(
    cup: scottishCup, country: scotland, isFilledUp: true, teams: 50, start: some(on(11, 11)),
    divisions: allScottish,
    entries: @[Entry(round: 0, teams: 38 .. 49),
               Entry(round: 2, teams: 20 .. 37),
               Entry(round: 4, teams: 0 .. 19)],
    breaks: @[LeagueBreak(rounds: 2 .. 3, divisions: @[scottishSecond, scottishThird]),
              LeagueBreak(rounds: 4 .. 7, divisions: @[scottishPremier, scottishFirst])],
    singleRounds: never, lastRound: 12,
    rounds: @[
      planned(firstRound, 7, 12, replay, 2),
      planned(firstRound, 18, 12, extraTimeAndPenalties, 2, replayedMatch),
      planned(secondRound, 4, 1, replay, 4),
      planned(secondRound, 15, 1, extraTimeAndPenalties, 4, replayedMatch),
      planned(thirdRound, 25, 1, replay, 6),
      planned(thirdRound, 5, 2, extraTimeAndPenalties, 6, replayedMatch),
      planned(fourthRound, 15, 2, replay, 8),
      planned(fourthRound, 26, 2, extraTimeAndPenalties, 8, replayedMatch),
      planned(quarterFinal, 7, 3, replay, 10),
      planned(quarterFinal, 18, 3, extraTimeAndPenalties, 10, replayedMatch),
      planned(semiFinal, 5, 4, replay, 12, singleMatch, onNeutralGround),
      planned(semiFinal, 9, 4, extraTimeAndPenalties, 12, replayedMatch, onNeutralGround),
      planned(final, 16, 5, extraTimeAndReplay, 0, singleMatch, inNationalStadium),
      planned(final, 20, 5, extraTimeAndPenalties, 0, replayedMatch, inNationalStadium)])

  scottishLeagueCupPlan* = CupPlan(
    cup: scottishLeagueCup, country: scotland, teams: 38,
    divisions: allScottish,
    entries: @[Entry(round: 0, teams: 26 .. 37),
               Entry(round: 2, teams: 0 .. 25)],
    breaks: @[LeagueBreak(rounds: 0 .. 1, divisions: @[scottishSecond, scottishThird]),
              LeagueBreak(rounds: 2 .. 3, divisions: allScottish),
              LeagueBreak(rounds: 4 .. 5, divisions: @[scottishPremier, scottishFirst])],
    singleRounds: never, lastRound: 10,
    rounds: @[
      planned(firstRound, 3, 8, extraTimeAndPenalties, 2),
      unused(firstRound, replayedMatch, extraTimeAndPenalties, 2),
      planned(secondRound, 17, 8, extraTimeAndPenalties, 4),
      unused(secondRound, replayedMatch, extraTimeAndPenalties, 4),
      planned(thirdRound, 28, 8, extraTimeAndPenalties, 6),
      unused(thirdRound, replayedMatch, extraTimeAndPenalties, 6),
      planned(quarterFinal, 18, 9, extraTimeAndPenalties, 8),
      unused(quarterFinal, replayedMatch, extraTimeAndPenalties, 8),
      planned(semiFinal, 23, 10, extraTimeAndPenalties, 10, singleMatch, onNeutralGround),
      unused(semiFinal, replayedMatch, extraTimeAndPenalties, 10, onNeutralGround),
      planned(final, 24, 11, extraTimeAndPenalties, 0, singleMatch, inNationalStadium),
      unused(final, replayedMatch, extraTimeAndPenalties, 0, inNationalStadium)])

  windscreenShieldPlan* = CupPlan(
    cup: windscreenShield, country: england, teams: 48, isQuiet: true, drawRule: regional,
    divisions: @[englishSecond, englishThird, englishFirst],
    groups: some(GroupPlan(size: 3, matches: 2, through: 2, isRegional: true)), firstKnockout: 3,
    entries: @[Entry(round: 0, teams: 0 .. 47)],
    singleRounds: never, lastRound: 11,
    rounds: plannedGroups([on(24, 9), on(15, 10), on(5, 11)], limit = 3) & @[
      planned(secondRound, 26, 11, suddenDeath, 5),
      unused(secondRound, singleMatch, suddenDeath, 5),
      planned(areaQuarterFinal, 7, 1, suddenDeath, 7),
      unused(areaQuarterFinal, singleMatch, suddenDeath, 7),
      planned(areaSemiFinal, 28, 1, suddenDeath, 9),
      unused(areaSemiFinal, singleMatch, suddenDeath, 9),
      planned(areaFinal, 3, 3, noDecider, 11, firstLeg),
      planned(areaFinal, 10, 3, awayGoalsAndExtraTime, 11, secondLeg),
      planned(final, 11, 4, suddenDeath, 0, singleMatch, inNationalStadium)])

  scottishChallengeCupPlan* = CupPlan(
    cup: scottishChallengeCup, country: scotland, teams: 30, isQuiet: true,
    divisions: @[scottishFirst, scottishSecond, scottishThird],
    entries: @[Entry(round: 0, teams: 2 .. 29),
               Entry(round: 2, teams: 0 .. 1)],
    breaks: @[LeagueBreak(rounds: 0 .. 3, divisions: @[scottishFirst, scottishSecond,
                                                       scottishThird])],
    singleRounds: never, lastRound: 8,
    rounds: @[
      planned(firstRound, 21, 8, extraTimeAndPenalties, 2),
      unused(firstRound, replayedMatch, extraTimeAndPenalties, 2),
      planned(secondRound, 11, 9, extraTimeAndPenalties, 4),
      unused(secondRound, replayedMatch, extraTimeAndPenalties, 4),
      planned(quarterFinal, 25, 9, extraTimeAndPenalties, 6),
      unused(quarterFinal, replayedMatch, extraTimeAndPenalties, 6),
      planned(semiFinal, 2, 10, extraTimeAndPenalties, 8, singleMatch, onNeutralGround),
      unused(semiFinal, replayedMatch, extraTimeAndPenalties, 8, onNeutralGround),
      planned(final, 3, 11, extraTimeAndPenalties, 0, singleMatch, inNationalStadium),
      unused(final, replayedMatch, extraTimeAndPenalties, 0, inNationalStadium)])

func planLeagueCup*(inEurope: int): CupPlan =
  ## The English League Cup, with so many clubs that also play in Europe and enter it last. For each
  ## of them, two more have to begin in the first round.
  const teams = 92
  let entering = 36 - 2 * inEurope ## before the second round
  CupPlan(
    cup: englishLeagueCup, country: england, teams: teams, drawRule: withSeeds,
    divisions: @[englishPremier, englishFirst, englishSecond, englishThird],
    entries: @[Entry(round: 0, teams: entering .. teams - 1),
               Entry(round: 2, teams: inEurope .. entering - 1),
               Entry(round: 4, teams: 0 .. inEurope - 1)],
    breaks: @[LeagueBreak(rounds: 0 .. 1, divisions: @[englishSecond, englishThird]),
              LeagueBreak(rounds: 2 .. 4, divisions: @[englishPremier, englishFirst]),
              LeagueBreak(rounds: 5 .. 6, divisions: @[englishPremier])],
    singleRounds: 4 .. 6, lastRound: 9,
    rounds: @[
      planned(firstRound, 13, 8, noDecider, 1, firstLeg),
      planned(firstRound, 20, 8, extraTimeAndAwayGoals, 2, secondLeg),
      planned(secondRound, 17, 9, noDecider, 3, firstLeg),
      planned(secondRound, 1, 10, extraTimeAndAwayGoals, 4, secondLeg),
      planned(thirdRound, 29, 10, extraTimeAndPenalties, 5),
      planned(fourthRound, 3, 12, extraTimeAndPenalties, 6),
      planned(quarterFinal, 7, 1, extraTimeAndPenalties, 7),
      planned(semiFinal, 8, 2, noDecider, 8, firstLeg),
      planned(semiFinal, 18, 2, extraTimeAndAwayGoals, 9, secondLeg),
      planned(final, 28, 3, extraTimeAndPenalties, 0, singleMatch, inNationalStadium)])
