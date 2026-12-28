## A match while it is played: all that its rules know and change, and who watches it.

import std/options
from ../teams/availability import Notice
import ../[games, random, teams]
import ../clubs/distances
import ../players/skills
import ../teams/lineups
import match_events, match_tasks, matches
export distances, games, lineups, match_events, match_tasks, matches, random

type
  Stage* = ref object of RootObj
    ## Where a match is played: whoever shows it, and what happens there by other rules. This one
    ## shows nothing. Whatever it changes of the contest counts from then on.
  OldMistake* = enum
    ## What the original does wrongly in a match, if it is to stay.
    foulsForOther ## the man with the fouler's number on the other side tried the tackle
    hushedCrowd ## home fans calm the visitors if there are more than the ground can hold
    ratedOnce ## whoever went off is rated when somebody looks, and then never again
    leaningLeft ## the left-back is mostly at the own goal, and runs from the left are longer
    staminaByExperience ## the young have little of it, and the old as much as ever
    blamelessKeepers ## no goalkeeper is marked down for letting in a weak shot
    oneSidedFreeKicks ## nobody shoots with a free kick from the right in front of the goal
    strangersAtHome ## only Asians feel at home in the team of their country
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

method isWithCountry*(stage: Stage; contest: Contest; player: PlayerId): bool {.
    base, gcsafe.} = false
  ## Is a player with his national team now?

method findCupBar*(stage: Stage; contest: Contest; side: MatchSide;
                   player: PlayerId): Option[Notice] {.base, gcsafe.} =
  ## Why the rules of the competition do not let him play for a team, if they do not.
  none(Notice)

method notePlace*(stage: Stage; contest: var Contest; player: PlayerId; place: int) {.
    base, gcsafe.} = discard
  ## Somebody plays for his club at a place of the formation, and gets used to it.

template team*(contest: Contest; side: MatchSide): untyped = contest.match.teams[side]

template clubOf*(contest: Contest; side: MatchSide): untyped =
  ## The club that is a side of the match.
  contest.game.clubs[contest.match.teams[side].club.get]

template wearerOf*(contest: Contest; side: MatchSide; shirt: int): untyped =
  ## The player who wears a shirt.
  contest.game.players[contest.clubOf(side).shirts[shirt].wearer.get]

func isLedByHuman*(contest: Contest; side: MatchSide): bool =
  contest.game.isLedByHuman(contest.team(side).club.get)

func hasPerson*(contest: Contest): bool =
  ## Does a person lead one of the teams?
  contest.isLedByHuman(homeSide) or contest.isLedByHuman(awaySide)

func isShown*(contest: Contest): bool =
  ## Does anybody watch?
  contest.match.showing == wholeMatch or contest.hasPerson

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
