## A match while it is played: all that its rules know and change, and who watches it.

import std/options
import games, lineups, match_events, match_tasks, matches, random, skills, teams
export games, lineups, match_events, match_tasks, matches, random

type
  Stage* = ref object of RootObj
    ## Where a match is played: whoever shows it, and what happens there by other rules. This one
    ## shows nothing. Whatever it changes of the contest counts from then on.
  OldMistake* = enum
    ## What the original does wrongly in a match, if it is to stay.
    foulsForOther ## the man with the fouler's number on the other side tried the tackle
    hushedCrowd ## home fans calm the visitors if there are more than the ground can hold
  Contest* = object
    game*: Game
    match*: Match
    skills*: array[MatchSide, array[1 .. shirtCount, TaskSkills]]
    skilledPlaces*: array[MatchSide, array[1 .. shirtCount, Option[int]]]
      ## the places that the skills were last worked out for
    random*: Random
    stage*: Stage
    mistakes*: set[OldMistake]

method report*(stage: Stage; contest: var Contest; event: Event) {.base, gcsafe.} = discard
  ## Something happened in a match that is shown.

method beginPart*(stage: Stage; contest: var Contest) {.base, gcsafe.} = discard
  ## The teams are about to come out for a part of the match.

method beginPlay*(stage: Stage; contest: var Contest) {.base, gcsafe.} = discard
  ## They are ready.

method beginPassage*(stage: Stage; contest: var Contest; isSetPiece: bool) {.base, gcsafe.} =
  ## Play goes on.
  discard

method notePressure*(stage: Stage; contest: var Contest; side: MatchSide) {.base, gcsafe.} =
  ## A side has the ball near the other's goal.
  discard

method beginMinute*(stage: Stage; contest: var Contest) {.base, gcsafe.} = discard
  ## The clock went on.

method noteIncident*(stage: Stage; contest: var Contest) {.base, gcsafe.} = discard
  ## The list of what happened got longer.

method wait*(stage: Stage; contest: var Contest; passage: int) {.base, gcsafe.} = discard
  ## A passage of play is over, the first one of a minute being 0. Somebody may stop the match now.

method takeBreak*(stage: Stage; contest: var Contest) {.base, gcsafe.} = discard
  ## A part of the match is over, but not the match.

method askForChange*(stage: Stage; contest: var Contest; side: MatchSide) {.base, gcsafe.} =
  ## A team that a person leads has lost a player.
  discard

method askForPenaltyTakers*(stage: Stage; contest: var Contest; side: MatchSide) {.base, gcsafe.} =
  ## A team that a person leads needs them for a shootout.
  discard

method beginShootout*(stage: Stage; contest: var Contest) {.base, gcsafe.} = discard

method injure*(stage: Stage; contest: var Contest; player: PlayerId; isHead: bool) {.
    base, gcsafe.} =
  ## Decide what kind of injury a player has, and for how long.
  discard

method isKeptAway*(stage: Stage; contest: Contest; side: MatchSide; player: PlayerId): bool {.
    base, gcsafe.} =
  ## Can a player of a team not take part because he is with his country, or because of the rules of
  ## the competition?
  discard

func wrapByte*(number: int): int = ((number + 0x80) and 0xFF) - 0x80
  ## The original keeps some numbers in 8 bits.

template team*(contest: Contest; side: MatchSide): untyped = contest.match.teams[side]

template clubOf*(contest: Contest; side: MatchSide): untyped =
  ## The club that is a side of the match.
  contest.game.clubs[contest.match.teams[side].club.get]

template wearerOf*(contest: Contest; side: MatchSide; shirt: int): untyped =
  ## The player who wears a shirt.
  contest.game.players[contest.clubOf(side).shirts[shirt].wearer.get]

func isLedByHuman*(contest: Contest; side: MatchSide): bool =
  contest.game.isLedByHuman(contest.team(side).club.get)

func isShown*(contest: Contest): bool =
  ## Does anybody watch?
  contest.match.isShown or contest.isLedByHuman(homeSide) or contest.isLedByHuman(awaySide)

proc report*(contest: var Contest; event: Event) =
  ## Tell whoever watches.
  if contest.isShown: contest.stage.report(contest, event)

func lastShirt*(contest: Contest): int =
  ## The highest number that a player has in this competition.
  lineupSize + contest.game.competitions[contest.match.competition.get].substitutes

iterator shirtsOnPitch*(contest: Contest; side: MatchSide): int =
  ## Those who play now.
  for shirt in 1 .. contest.lastShirt:
    if contest.clubOf(side).shirts[shirt].wearer.isSome and
        contest.team(side).appearances[shirt].isOnPitch:
      yield shirt

func isOnPitch*(contest: Contest; side: MatchSide; shirt: int): bool =
  ## Does the wearer of this shirt play now? There may be no such shirt.
  shirt in 1 .. shirtCount and contest.clubOf(side).shirts[shirt].wearer.isSome and
    contest.team(side).appearances[shirt].isOnPitch

func isInGoal*(contest: Contest; side: MatchSide; shirt: int): bool =
  contest.clubOf(side).shirts[shirt].place == goalPlace

func ageOf*(contest: Contest; player: Player): int = player.age(contest.game.today.get)

func limitOf*(contest: Contest; player: Player; limit: AgeLimit): int =
  ## The highest number that a player can have at his age in some attributes.
  player.highestSkill(contest.ageOf(player), limit)

func minutesPlayed*(match: Match; appearance: Appearance): int =
  ## How long somebody has played.
  (if appearance.isOnPitch: match.minute else: appearance.minuteOff) - appearance.minuteOn

func goalsInTie*(team: MatchTeam): int = team.goals + team.firstLegGoals
  ## With those of the first leg, if there was one.

func isLevel*(match: Match): bool =
  ## Would the match have no winner now?
  match.teams[homeSide].goalsInTie == match.teams[awaySide].goalsInTie

func isOver*(contest: Contest): bool =
  ## Has a goal in extra time ended the match?
  template teams: untyped = contest.match.teams
  contest.match.period in {firstExtraTime, secondExtraTime} and
    contest.match.rules.afterDraw == suddenDeath and
    teams[homeSide].goals != teams[awaySide].goals

proc noteIncident*(contest: var Contest; side: MatchSide; shirt: int; kind: IncidentKind) =
  ## Remember something for the reports of the match.
  contest.match.incidents.add Incident(side: side, shirt: shirt, kind: kind,
                                       minute: contest.match.minuteToNote)
  if contest.isShown: contest.stage.noteIncident(contest)
