## The rounds of competitions, and what is known of their past.

import std/options
import ../[calendar, lists]

# --- Rounds ---
# The rounds of competitions: what they are called, when they are played and by which rules.

type
  RoundStage* = enum
    ## How far a competition is in a round. Leagues have no stages.
    noStage, preliminaryRound, firstRound, secondRound, thirdRound, fourthRound, fifthRound,
    sixthRound, quarterFinal, semiFinal, final, championsLeagueStage, groupStage, openingMatch,
    firstPhase, secondPhase, thirdPlacePlayoff, unusedStage, domesticSemiFinal, domesticFinal,
    areaQuarterFinal, areaSemiFinal, areaFinal,
    friendlyMatch ## of a competition without rounds
  Leg* = enum
    singleMatch, replayedMatch, firstLeg, secondLeg
  AfterDraw* = enum
    ## What has to happen in a round of a cup if both teams have the same number of goals.
    noDecider, replay, penaltyShootout, extraTimeAndReplay, extraTimeAndPenalties,
    awayGoalsAndPenalties, awayGoalsAndExtraTime, suddenDeath, extraTimeAndAwayGoals
  GroundRule* = enum
    ## Where the matches of a round are played.
    onOwnGround, onNeutralGround, inNationalStadium, onFixedGround, inHostCountry
  CompetitionRound* = object
    stage*: RoundStage
    leg*: Leg
    date*: Option[Date] ## when it should be played
    afterDraw*: AfterDraw
    limit*: int ## the number of a round before which this one has to be over, or 0
    groundRule*: GroundRule
  Progress* = object
    ## How far a team came in a competition when it was last in it.
    season*: Option[int] ## none if it never was
    round*: CompetitionRound

const lateStages = {semiFinal, domesticFinal, areaFinal} ## before a final, or the end of a part

func isLastRound*(round: CompetitionRound): bool = round.stage == final
  ## Is it the final?

func isSecondLeg*(round: CompetitionRound): bool = round.leg == secondLeg

func isSemiFinal*(round: CompetitionRound): bool = round.stage in lateStages

func isInGroups*(round: CompetitionRound): bool =
  ## Do the teams play for places in a table, if the competition has any?
  round.stage in {noStage, championsLeagueStage .. firstPhase}

func baseStage*(round: CompetitionRound): RoundStage =
  ## The stage that a round belongs to: the opening match is one of the first phase.
  case round.stage
  of openingMatch: firstPhase
  of thirdPlacePlayoff: semiFinal
  else: round.stage

# --- Competition past ---
# What is known of a competition besides its matches: who won it before, and who is seeded.

type
  PastFinal* = object
    ## How a competition ended in one year.
    year*: int
    host*, winner*, runnerUp*: Option[ClubId]
    isShared*: bool ## both have won
  Seed* = object
    team*: ClubId
    group*: int ## the best seeds are the first ones, from 1

func seedsOf*(seeds: openArray[Seed]; group: int): seq[ClubId] =
  result = @[]
  for seed in seeds:
    if seed.group == group: result.add seed.team

func countGroups*(seeds: openArray[Seed]): int =
  result = 0
  for seed in seeds: result = max(result, seed.group)
