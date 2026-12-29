## The knockout cups of all countries, and their super cups.

import std/options
import cup_plans

# --- British cups ---
# The knockout cups of England and Scotland.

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
    groups: some(GroupPlan(size: 3, matches: 2, through: 2, draw: byHalves)), firstKnockout: 3,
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

# --- Continental cups ---
# The knockout cups of the other countries.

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

# --- Super cups ---
# The super cups, in which the champions of a country meet the winners of its cup.

type
  Substitute* = enum
    ## Who plays if one club has won both.
    runnerUp ## of the league, by its history
    secondInTable
    nextBest ## of the last season, who is not in it yet
  SuperCupPlan* = object
    cup*, league*, nationalCup*: FamousCompetition
    country*: Country
    rounds*: seq[PlannedRound]
    substitute*: Substitute
    drawsAgain*: bool ## chance decides once more who is called the home team

const
  firstCharityShield = 1997 ## of the game, which was a week earlier
  plans = [
    SuperCupPlan(cup: charityShield, country: england, league: englishPremier, nationalCup: faCup,
                 substitute: runnerUp,
                 rounds: @[planned(noStage, 10, 8, penaltyShootout, 0, singleMatch,
                                   inNationalStadium)]),
    SuperCupPlan(cup: italianSuperCup, country: italy, league: italianFirst,
                 nationalCup: italianCup, substitute: nextBest, drawsAgain: true,
                 rounds: @[planned(noStage, 23, 8, extraTimeAndPenalties)]),
    SuperCupPlan(cup: spanishSuperCup, country: spain, league: spanishFirst,
                 nationalCup: spanishCup, substitute: nextBest,
                 rounds: @[planned(final, 4, 8, noDecider, 1, firstLeg),
                           planned(final, 11, 8, awayGoalsAndExtraTime, 0, secondLeg)]),
    SuperCupPlan(cup: dutchSuperCup, country: netherlands, league: dutchFirst,
                 nationalCup: dutchCup, substitute: nextBest, drawsAgain: true,
                 rounds: @[planned(noStage, 13, 8, penaltyShootout, 0, singleMatch,
                                   inNationalStadium)]),
    SuperCupPlan(cup: belgianSuperCup, country: belgium, league: belgianFirst,
                 nationalCup: belgianCup, substitute: secondInTable, drawsAgain: true,
                 rounds: @[planned(noStage, 3, 8, penaltyShootout, 0, singleMatch,
                                   inNationalStadium)]),
    SuperCupPlan(cup: portugueseOther, country: portugal, league: portugueseFirst,
                 nationalCup: portugueseCup, substitute: nextBest,
                 rounds: @[planned(final, 15, 8, noDecider, 1, firstLeg),
                           planned(final, 10, 9, awayGoalsAndExtraTime, 0, secondLeg)] &
                         portugueseCupPlan.rounds)]
      # The list has no end mark in the original, so the rounds of the cup follow, never played.

func superCupFor*(cup: FamousCompetition; season: int): SuperCupPlan =
  ## How a super cup is played in the season that begins in a year.
  result = SuperCupPlan()
  for plan in plans:
    if plan.cup == cup: result = plan
  if cup == charityShield and season == firstCharityShield: result.rounds[0].day = some(on(3, 8))
