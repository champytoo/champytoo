## The knockout cups of the other countries.

import cup_plans

const
  dutchCupPlan* = CupPlan(
    cup: dutchCup, country: netherlands, isFilledUp: true, teams: 60, isQuiet: true,
    divisions: @[dutchFirst, dutchSecond],
    groups: some(GroupPlan(size: 4, matches: 6, through: 2)), firstKnockout: 6,
    entries: @[Entry(round: 0, teams: 4 .. 59),
               Entry(round: 6, teams: 0 .. 3)],
    breaks: @[LeagueBreak(rounds: 0 .. 15, divisions: @[dutchFirst, dutchSecond])],
    singleRounds: never, lastRound: 14,
    rounds: plannedGroups([on(13, 8), on(23, 8), on(27, 8), on(30, 8), on(3, 9), on(6, 9)],
                          limit = 6) & @[
      planned(secondRound, 29, 11, extraTimeAndPenalties, 8), unused(),
      planned(thirdRound, 24, 1, extraTimeAndPenalties, 10), unused(),
      planned(quarterFinal, 25, 2, extraTimeAndPenalties, 12), unused(),
      planned(semiFinal, 27, 3, extraTimeAndPenalties, 14), unused(),
      planned(final, 16, 5, extraTimeAndPenalties, 0, singleMatch, inNationalStadium), unused()])
  germanLeagueCupPlan* = CupPlan(
    cup: germanLeagueCup, country: germany, teams: 6, isQuiet: true, drawRule: asPlanned,
    divisions: @[germanFirst], holders: @[germanFirst, germanCup],
    entries: @[Entry(round: 0, teams: 2 .. 5),
               Entry(round: 1, teams: 0 .. 1)],
    pairings: @[@[[0, 3], [1, 2]], @[[2, 0], [3, 1]], @[[0, 1]]],
    singleRounds: 0 .. 1, lastRound: 2,
    rounds: @[planned(firstRound, 19, 7, penaltyShootout, 1),
              planned(semiFinal, 23, 7, penaltyShootout, 2),
              planned(final, 26, 7, penaltyShootout, 0, singleMatch, onNeutralGround)])
  germanCupPlan* = CupPlan(
    cup: germanCup, country: germany, isFilledUp: true, teams: 64,
    divisions: @[germanFirst, germanSecond],
    entries: @[Entry(round: 0, teams: 0 .. 63)],
    breaks: @[LeagueBreak(rounds: 0 .. 11, divisions: @[germanFirst, germanSecond])],
    singleRounds: never, lastRound: 10,
    rounds: @[
      planned(firstRound, 24, 8, extraTimeAndPenalties, 2), unused(firstRound, replayedMatch),
      planned(secondRound, 20, 9, extraTimeAndPenalties, 4), unused(secondRound, replayedMatch),
      planned(thirdRound, 25, 10, extraTimeAndPenalties, 6), unused(thirdRound, replayedMatch),
      planned(quarterFinal, 13, 3, extraTimeAndPenalties, 8), unused(quarterFinal, replayedMatch),
      planned(semiFinal, 24, 4, extraTimeAndPenalties, 10), unused(semiFinal, replayedMatch),
      planned(final, 25, 5, extraTimeAndPenalties, 0, singleMatch, onNeutralGround),
      unused(final, replayedMatch)])

  italianCupPlan* = CupPlan(
    cup: italianCup, country: italy, isFilledUp: true, teams: 46, drawRule: lowerAtHome,
    divisions: @[italianFirst, italianSecond],
    entries: @[Entry(round: 0, teams: 18 .. 45),
               Entry(round: 2, teams: 0 .. 17)],
    breaks: @[LeagueBreak(rounds: 0 .. 3, divisions: @[italianFirst, italianSecond])],
    singleRounds: never, lastRound: 10,
    rounds: @[
      planned(firstRound, 17, 8, penaltyShootout, 1), unused(semiFinal),
      planned(secondRound, 28, 8, replay, 3),
      planned(secondRound, 18, 9, extraTimeAndPenalties, 0, replayedMatch),
      planned(thirdRound, 23, 10, noDecider, 5),
      planned(thirdRound, 6, 11, extraTimeAndPenalties, 0, replayedMatch),
      planned(quarterFinal, 27, 11, noDecider, 7, firstLeg),
      planned(quarterFinal, 18, 12, awayGoalsAndExtraTime, 0, secondLeg),
      planned(semiFinal, 5, 2, noDecider, 9, firstLeg),
      planned(semiFinal, 19, 2, awayGoalsAndExtraTime, 0, secondLeg),
      planned(final, 8, 4, noDecider, 11, firstLeg),
      planned(final, 29, 4, awayGoalsAndExtraTime, 0, secondLeg)])

  frenchCupPlan* = CupPlan(
    cup: frenchCup, country: france, isFilledUp: true, teams: 48,
    divisions: @[frenchFirst, frenchSecond],
    entries: @[Entry(round: 0, teams: 16 .. 47),
               Entry(round: 2, teams: 0 .. 15)],
    breaks: @[LeagueBreak(rounds: 0 .. 11, divisions: @[frenchFirst, frenchSecond])],
    singleRounds: never, lastRound: 10,
    rounds: @[
      planned(firstRound, 11, 1, extraTimeAndPenalties, 4), unused(),
      planned(secondRound, 1, 2, extraTimeAndPenalties, 6), unused(),
      planned(thirdRound, 22, 2, extraTimeAndPenalties, 8), unused(),
      planned(quarterFinal, 15, 3, extraTimeAndPenalties, 10), unused(),
      planned(semiFinal, 12, 4, extraTimeAndPenalties, 12), unused(),
      planned(final, 3, 5, extraTimeAndPenalties, 0, singleMatch, inNationalStadium), unused()])

  frenchLeagueCupPlan* = CupPlan(
    cup: frenchLeagueCup, country: france, teams: 32,
    divisions: @[frenchFirst, frenchSecond],
    entries: @[Entry(round: 0, teams: 0 .. 31)],
    breaks: @[LeagueBreak(rounds: 2 .. 5, divisions: @[frenchFirst, frenchSecond]),
              LeagueBreak(rounds: 6 .. 9, divisions: @[frenchFirst])],
    singleRounds: never, lastRound: 10,
    rounds: @[
      planned(firstRound, 2, 10, extraTimeAndPenalties, 2), unused(),
      planned(secondRound, 6, 11, extraTimeAndPenalties, 4), unused(),
      planned(quarterFinal, 25, 12, extraTimeAndPenalties, 6), unused(),
      planned(semiFinal, 2, 4, extraTimeAndPenalties, 8), unused(),
      planned(final, 4, 6, extraTimeAndPenalties, 0, singleMatch, inNationalStadium), unused()])

  spanishCupPlan* = CupPlan(
    cup: spanishCup, country: spain, isFilledUp: true, teams: 46,
    divisions: @[spanishFirst, spanishSecond],
    entries: @[Entry(round: 0, teams: 6 .. 45),
               Entry(round: 4, teams: 0 .. 5)],
    breaks: @[LeagueBreak(rounds: 0 .. 10, divisions: @[spanishFirst, spanishSecond])],
    singleRounds: never, lastRound: 10,
    rounds: @[
      planned(firstRound, 14, 8, noDecider, 1, firstLeg),
      planned(firstRound, 28, 8, awayGoalsAndExtraTime, 2, secondLeg),
      planned(secondRound, 18, 9, noDecider, 3, firstLeg),
      planned(secondRound, 2, 10, awayGoalsAndExtraTime, 4, secondLeg),
      planned(thirdRound, 23, 10, noDecider, 5, firstLeg),
      planned(thirdRound, 6, 11, awayGoalsAndExtraTime, 6, secondLeg),
      planned(quarterFinal, 1, 1, noDecider, 7, firstLeg),
      planned(quarterFinal, 15, 1, awayGoalsAndExtraTime, 8, secondLeg),
      planned(semiFinal, 2, 4, noDecider, 9, firstLeg),
      planned(semiFinal, 16, 4, awayGoalsAndExtraTime, 10, secondLeg),
      planned(final, 26, 5, extraTimeAndPenalties)])

  belgianCupPlan* = CupPlan(
    cup: belgianCup, country: belgium, isFilledUp: true, teams: 46,
    divisions: @[belgianFirst, belgianSecond],
    entries: @[Entry(round: 0, teams: 18 .. 45),
               Entry(round: 2, teams: 0 .. 17)],
    breaks: @[LeagueBreak(rounds: 0 .. 11, divisions: @[belgianFirst, belgianSecond])],
    singleRounds: never, lastRound: 10,
    rounds: @[
      planned(preliminaryRound, 27, 8, extraTimeAndPenalties, 2), unused(),
      planned(firstRound, 10, 12, extraTimeAndPenalties, 4), unused(),
      planned(secondRound, 21, 1, extraTimeAndPenalties, 6), unused(),
      planned(quarterFinal, 21, 2, extraTimeAndPenalties, 8), unused(),
      planned(semiFinal, 14, 4, extraTimeAndPenalties, 10), unused(),
      planned(final, 16, 5, extraTimeAndPenalties), unused()])

  portugueseCupPlan* = CupPlan(
    cup: portugueseCup, country: portugal, isFilledUp: true, teams: 46,
    divisions: @[portugueseFirst, portugueseSecond],
    entries: @[Entry(round: 0, teams: 6 .. 45),
               Entry(round: 4, teams: 0 .. 5)],
    breaks: @[LeagueBreak(rounds: 0 .. 11, divisions: @[portugueseFirst, portugueseSecond])],
    singleRounds: never, lastRound: 10,
    rounds: @[
      planned(firstRound, 6, 10, extraTimeAndReplay, 2),
      planned(firstRound, 10, 10, extraTimeAndPenalties, 2, replayedMatch),
      planned(secondRound, 10, 11, extraTimeAndReplay, 4),
      planned(secondRound, 14, 11, extraTimeAndPenalties, 4, replayedMatch),
      planned(thirdRound, 8, 12, extraTimeAndReplay, 6),
      planned(thirdRound, 12, 12, extraTimeAndPenalties, 6, replayedMatch),
      planned(quarterFinal, 11, 2, extraTimeAndReplay, 8),
      planned(quarterFinal, 15, 2, extraTimeAndPenalties, 8, replayedMatch),
      planned(semiFinal, 9, 3, extraTimeAndReplay, 10),
      planned(semiFinal, 13, 3, extraTimeAndPenalties, 10, replayedMatch),
      planned(final, 30, 4, extraTimeAndReplay),
      planned(final, 4, 5, extraTimeAndPenalties, 0, replayedMatch)])
