## Bring a player on for another during a match.

import std/options
import games, lineups, matches

const
  firstHalf = 1
  halfTime = 45

func isReplaceable(appearance: Appearance): bool =
  ## Is he on the pitch, or does he lie there injured?
  appearance.isOnPitch or appearance.status == injured

func sortOut*(team: MatchTeam; number, other: int): Option[tuple[coming, leaving: int]] =
  ## Which one of two shirts comes on for the other, in whatever order they are given.
  template appearances: untyped = team.appearances
  if appearances[number].status == onBench and appearances[other].isReplaceable:
    some((number, other))
  elif appearances[other].status == onBench and appearances[number].isReplaceable:
    some((other, number))
  else: none(tuple[coming, leaving: int])

func canSubstitute*(team: MatchTeam; competition: Competition): bool =
  ## May the team still bring somebody on?
  team.substitutions < competition.mostSubstitutions

func minuteToNote(match: Match): int =
  ## What happens after the first 45 minutes counts as the 45th.
  if match.half == firstHalf: min(match.minute, halfTime) else: match.minute

func substitute*(match: var Match; side: MatchSide; club: var Club; coming, leaving: int) =
  ## Bring one shirt on for another, who leaves him his place.
  let minute = match.minuteToNote
  template team: untyped = match.teams[side]
  team.appearances[coming].status = cameOn
  team.appearances[coming].minuteOn = minute
  let wasInjured = team.appearances[leaving].status == injured
  team.appearances[leaving].status = if wasInjured: carriedOff else: replaced
  team.appearances[leaving].minuteOff = minute
  inc team.substitutions
  inc team.replacedCount
  club.swapPlaces(coming, leaving)
