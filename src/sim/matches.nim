## The match that is played or shown.

import std/options
import calendar, clubs, lists, pitch

type
  MatchSide* = enum
    homeSide, awaySide
  Period* = enum
    ## The parts of a match, in the order they come.
    firstHalf, secondHalf, firstExtraTime, secondExtraTime, shootout
  AppearanceStatus* = enum
    onBench, replaced, carriedOff, sentOff, injured, playing, cameOn
  Deed* = enum
    ## What is counted of a player. The key ones made or prevented a chance.
    passes, keyPasses, tackles, keyTackles, headers, keyHeaders, clearances, keyClearances, shots,
    saves,
    otherWork ## such as to get the ball from a teammate
  Tally* = object
    tried*, done*: int ## for shots: those on target; for saves: shots, and points for saving them
  Appearance* = object
    ## What whoever wears one of the shirts did in the match so far.
    wearer*: Option[PlayerId] ## as of the last time that somebody was rated
    status*: AppearanceStatus
    minuteOn*, minuteOff*: int
    foulsSinceCard*: int ## those that the referee remembers
    yellowCards*, redCard*: int
    disciplinePoints*: int
    fouledBy*: int ## the shirt of the opponent who fouled him badly last, or 0
    tallies*: array[Deed, Tally]
    goals*, assists*, dribbles*: int
    fitness*, condition*: int ## at the last rating
    ratingPoints*: int ## in thousandths; 0 before the first rating
    rating*: int ## from 1 to 10
    ownLevel*: int ## how well he can play today
    level*: int ## how well he plays now, among his teammates
  Score* = object
    ## The goals of a team at the end of a part of the match, or -1 before it if somebody asks.
    halfTime*, fullTime*, extraTime*, shootout*: int
  ZoneCounts* = array[Zone, int]
  MatchTeam* = object
    ## One side of the match.
    club*: Option[ClubId]
    importance*: int ## of the match for the team, from 1 to 20
    colors*: Colors
    goals*: int
    firstLegGoals*: int
    score*: Score
    hasGoalkeeper*: bool ## or else nobody stops the ball
    lineStrengths*: array[Third, int] ## how many play in each part of the pitch, 20 for each man
    standing*: int ## how good those who play are taken to be
    effort*: int ## percent
    shotsOnTarget*, shotsOffTarget*, freeKicks*, corners*: int
    substitutions*: int
    replacedCount*: int ## how many went off for a substitute
    sentOffCount*: int
    shownCaptain*: int ## his shirt at the last rating
    zonesTried*, zonesWon*, zonesDefended*: ZoneCounts
    fans*: int
    appearances*: array[1 .. shirtCount, Appearance]
  IncidentKind* = enum
    goal, penaltyGoal, penaltyMissed, shootoutGoal, shootoutMiss, dismissal, injury, goalByOpponent
  Incident* = object
    ## What the reports of the match mention.
    side*: MatchSide
    shirt*, minute*: int
    kind*: IncidentKind
  AfterDraw* = enum
    ## What has to happen in a round of a cup if both teams have the same number of goals.
    noDecider, replay, penaltyShootout, extraTimeAndReplay, extraTimeAndPenalties,
    awayGoalsAndPenalties, awayGoalsAndExtraTime, suddenDeath, extraTimeAndAwayGoals
  Round* = object
    ## The part of a competition that a match belongs to.
    isSecondLeg*: bool
    isOfLeague*: bool ## that goes on for months
    isLast*: bool ## the final
    afterDraw*: AfterDraw
  Decision* = enum
    ## How the winner of a draw was found.
    undecided, homeByAwayGoals, awayByAwayGoals, homeByPenalties, awayByPenalties
  Match* = object
    competition*: Option[CompetitionId]
    round*: int
    rules*: Round
    venue*: ClubId ## whose ground it is
    isShown*: bool ## although nobody plays in it
    pressure*: int ## how many players are in front of the goal, high after a corner
    decision*: Decision
    teams*: array[MatchSide, MatchTeam]
    incidents*: seq[Incident]
    bestShirt*: int ## the man of the match, and his team
    bestTeam*: Option[ClubId]
    attendance*: int
    minute*: int
    period*: Period
    injuryTime*: int ## minutes
  Fixture* = object
    ## A match of the season, played or not.
    date*: Date
    competition*: CompetitionId
    round*: int ## of the competition
    teams*: array[MatchSide, ClubId]
    report*: Option[int] ## the number of what is written about it

const halfTime* = 45 ## minutes

func isOnPitch*(appearance: Appearance): bool = appearance.status in {playing, cameOn}

func other*(side: MatchSide): MatchSide = (if side == homeSide: awaySide else: homeSide)

func findSide*(match: Match; club: ClubId): Option[MatchSide] =
  ## The side of the match that a team is.
  for side, team in match.teams:
    if team.club == some(club): return some(side)

func opponentOf*(fixture: Fixture; club: ClubId): ClubId =
  ## The other one of the two teams.
  if fixture.teams[homeSide] == club: fixture.teams[awaySide] else: fixture.teams[homeSide]

func minuteToNote*(match: Match): int =
  ## When something happens now. What happens after the first 45 minutes counts as the 45th.
  if match.period == firstHalf: min(match.minute, halfTime) else: match.minute
