## The match that is played or shown.

import std/options
import ../[calendar, clubs, lists]
import ../competitions/rounds
import pitch

const mostImportance* = 20 ## of a match for a team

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
    yellowCards*: int
    redCard*: int ## how many matches one of today costs him in his country, or 0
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
    ## The goals of a team at the end of each part of the match. The home side has -1 for a part
    ## that is not over yet.
    halfTime*, fullTime*, extraTime*, shootout*: int
  ZoneCounts* = array[Zone, int]
  MatchTeam* = object
    ## One side of the match.
    club*: Option[ClubId]
    importance*: int ## of the match for the team, from 1 to `mostImportance`
    colors*: Colors
    goals*: int
    firstLegGoals*: int
    score*: Score
    hasGoalkeeper*: bool ## in goal when the match began, or on the bench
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
  Decision* = enum
    ## How the winner of a draw was found.
    undecided, homeByAwayGoals, awayByAwayGoals, homeByPenalties, awayByPenalties
  Showing* = enum
    ## What somebody sees of a match in which nobody plays.
    notShown, onlyReport, wholeMatch
  Match* = object
    competition*: Option[CompetitionId]
    round*: int
    rules*: CompetitionRound
    venue*: ClubId ## whose ground it is
    showing*: Showing
    pressure*: int ## how many players are in front of the goal, high after a corner
    decision*: Decision
    teams*: array[MatchSide, MatchTeam]
    incidents*: seq[Incident]
    bestShirt*: int ## of the man of the match; below 0 during the match, as he can still change
    bestTeam*: Option[ClubId] ## his team
    attendance*: int
    minute*: int
    period*: Period
    injuryTime*: int ## minutes
  ReportedName* = object
    ## The name of somebody who had a shirt in a match, which stays when he is long gone.
    firstName*, secondName*: string
    player*: Option[PlayerId] ## himself, if he is still in the game
  MatchReport* = object
    ## A match with all that is said about it, during it or years later.
    match*: Match
    names*: array[MatchSide, array[1 .. shirtCount, ReportedName]]
    occasion*: string ## the competition and its round
  Fixture* = object
    ## A match of the season, played or not.
    date*: Date
    place*: int ## in the list of that day
    competition*: CompetitionId
    round*: int ## of the competition
    teams*: array[MatchSide, ClubId]
    ground*: ClubId ## whose ground it is on
    isPlayed*: bool
    goals*: array[MatchSide, int]
    decision*: Decision
    isAnnounced*: bool ## the player was told when it is
    isToBeShown*: bool ## the player wants to see it, though it is not his own
    report*: Option[int] ## the number of what is written about it

const halfTime* = 45 ## minutes

func isOnPitch*(appearance: Appearance): bool = appearance.status in {playing, cameOn}

func other*(side: MatchSide): MatchSide = (if side == homeSide: awaySide else: homeSide)

func findSide*(match: Match; club: ClubId): Option[MatchSide] =
  ## The side of the match that a team is.
  for side, team in match.teams:
    if team.club == some(club): return some(side)
  none(MatchSide)

func goalsInTie*(team: MatchTeam): int = team.goals + team.firstLegGoals
  ## With those of the first leg, if there was one.

func isLevel*(match: Match): bool =
  ## Would the match have no winner now?
  match.teams[homeSide].goalsInTie == match.teams[awaySide].goalsInTie

func leadOf*(match: Match; side: MatchSide): int =
  ## By how much a team is ahead with the first leg. Penalties and away goals count as one more.
  const winners: array[MatchSide, set[Decision]] =
    [{homeByAwayGoals, homeByPenalties}, {awayByAwayGoals, awayByPenalties}]
  func count(side: MatchSide): int =
    match.teams[side].goalsInTie + ord(match.decision in winners[side])
  side.count - side.other.count

func opponentOf*(fixture: Fixture; club: ClubId): ClubId =
  ## The other one of the two teams.
  if fixture.teams[homeSide] == club: fixture.teams[awaySide] else: fixture.teams[homeSide]

func minuteToNote*(match: Match): int =
  ## When something happens now. What happens after the first 45 minutes counts as the 45th.
  if match.period == firstHalf: min(match.minute, halfTime) else: match.minute
