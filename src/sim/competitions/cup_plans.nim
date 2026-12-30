## What tells one cup from another: who enters when, on which days its rounds are, and how they are
## drawn. All of them follow the same rules, which are in `play/competitions/cups.nim`.

import std/options
import ../[calendar, games]
import famous_competitions, rounds

export famous_competitions, games, rounds, calendar

type
  PlannedRound* = object
    ## A round as it is planned for every season. `CompetitionRound` says what the fields mean.
    stage*: RoundStage
    leg*: Leg
    day*: Option[SeasonDay] ## none for a replay that there is never one of
    afterDraw*: AfterDraw
    limit*: int
    groundRule*: GroundRule
  Entry* = object
    ## Which teams join a cup before a round, by their places among those that take part.
    round*: int
    teams*: Slice[int]
  LeagueBreak* = object
    ## Divisions that do not play on the days of some rounds.
    rounds*: Slice[int]
    divisions*: seq[FamousCompetition]
  GroupDraw* = enum
    ## Who can come into which group.
    anywhere
    byHalves ## one half of the country is in the first groups, the other in the rest
    seedsApart ## the seeds are spread over all groups
    byStrength ## each group gets one of the best, one of the next best and so on
  SecondsRule* = enum
    ## What becomes of the teams in second place when all groups are over.
    likeFirst ## They go on, or are out, like the others: `through` says how many.
    bestGoOn ## only so many of them
    worstGoOut ## all but so many of them
    bestGoesOn ## and the others play for it once more
  GroupPlan* = object
    size*: int ## of a group
    matches*: int ## of each team
    through*: int ## so many go on
    seconds*: SecondsRule
    secondsCounted*: int ## so many of them are the best, or the worst
    firstRound*: int ## of all groups
    draw*: GroupDraw
  GroupSeat* = object
    ## A place in the final table of a group, both counted from 0.
    group*, line*: int
  DrawRule* = enum
    byChance
    lowerAtHome ## in the early rounds, whoever has the lower place in the leagues plays at home
    withSeeds ## the clubs of the first division do not meet each other when most of them enter,
              ## and chance decides once more who plays at home
    seededLate ## the same from some round on, for as long as it has eight matches
    asPlanned ## by the places at which teams entered, so that there is nothing to draw
    regional ## each half of the country plays for a place in the final
  Pairing = array[2, int] ## who is at home against whom, by their places among those left
  CupPlan* = object
    cup*: FamousCompetition
    country*: Country ## of a domestic cup
    divisions*: seq[FamousCompetition] ## whose clubs take part, the best first
    isFilledUp*: bool ## with clubs from below the divisions
    teams*: int ## that take part, or at most so many
    start*: Option[SeasonDay] ## of the first draw, if it is not on the first day of the season
    rounds*: seq[PlannedRound]
    singleRounds*: Slice[int] ## these have no replay and no second leg, so that one follows another
    lastRound*: int
    entries*: seq[Entry]
    breaks*: seq[LeagueBreak]
    drawRule*: DrawRule
    seededFrom*: int ## the first round in which seeds do not meet each other
    pairings*: seq[seq[Pairing]] ## for each round, if they are planned
    holders*: seq[FamousCompetition] ## whose last winners take part before anybody else
    groups*: Option[GroupPlan] ## that the cup begins with
    firstKnockout*: int ## the round after them
    knockoutOrder*: seq[GroupSeat] ## Each plays the next one there, if this is planned.
    lateRound*: Option[int]
      ## Teams that are out of another cup join after this round, so all wait a day for them.
    isQuiet*: bool ## nobody is told of the draws, and nothing is ever replayed

const never* = 1 .. 0

func planned*(stage: RoundStage; day, month: int; afterDraw: AfterDraw; limit = 0;
              leg = singleMatch; groundRule = onOwnGround): PlannedRound =
  PlannedRound(stage: stage, leg: leg, day: some(on(day, month)), afterDraw: afterDraw,
               limit: limit, groundRule: groundRule)

func unused*(stage = noStage; leg = singleMatch; afterDraw = noDecider; limit = 0;
             groundRule = onOwnGround): PlannedRound =
  ## A round that is only there because most have two.
  PlannedRound(stage: stage, leg: leg, afterDraw: afterDraw, limit: limit, groundRule: groundRule)

func twoLegs*(stage: RoundStage; first, second: SeasonDay; number: int;
              afterDraw = awayGoalsAndExtraTime): seq[PlannedRound] =
  ## Two rounds from this number on, each of which has to be over before the next one.
  @[planned(stage, first.day, first.month, noDecider, number + 1, firstLeg),
    planned(stage, second.day, second.month, afterDraw, number + 2, secondLeg)]

func withReplay*(stage: RoundStage; first, second: SeasonDay; number: int): seq[PlannedRound] =
  ## The same for a match and its replay, which both have to be over before the round after them.
  @[planned(stage, first.day, first.month, replay, number + 2),
    planned(stage, second.day, second.month, extraTimeAndPenalties, number + 2, replayedMatch)]

func finalOn*(day, month: int): PlannedRound =
  ## A final on a ground that is chosen long before.
  planned(final, day, month, extraTimeAndPenalties, 0, singleMatch, onFixedGround)

func seat*(group, line: int): GroupSeat = GroupSeat(group: group, line: line)

func areGroupsAt*(plan: CupPlan; round: int): bool =
  ## Does a round begin the matches in groups?
  plan.groups.isSome and plan.groups.get.firstRound == round

func roundAfter*(plan: CupPlan; round: int): int =
  ## Where the next stage begins.
  if plan.areGroupsAt(round): plan.firstKnockout
  elif round in plan.singleRounds: round + 1 else: round + 2

func plannedGroups*(days: openArray[SeasonDay]; limit = 0): seq[PlannedRound] =
  ## The days of the matches in groups.
  result = @[]
  for day in days:
    result.add planned(groupStage, day.day, day.month, noDecider, limit)
