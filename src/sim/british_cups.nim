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
