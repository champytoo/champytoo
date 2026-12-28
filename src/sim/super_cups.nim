## The super cups, in which the champions of a country meet the winners of its cup.

import std/options
import continental_cups, cup_plans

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
