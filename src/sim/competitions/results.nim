## What a result means in its competition: who is ahead, and whether that ends anything.

import std/options
import ../games
import ../matches/matches
import competition_ranks

type Consequence* = enum
  ## What follows from a match.
  countsInTable
  staysOpen ## a first leg, or a friendly match
  needsReplay
  winsPlayoff ## what that brings is up to the competition it belongs to
  winsTie
  winsCup

func leadOf*(match: Match; side: MatchSide): int =
  ## By how much a team is ahead with the first leg. Penalties and away goals count as one more.
  const winners: array[MatchSide, set[Decision]] =
    [{homeByAwayGoals, homeByPenalties}, {awayByAwayGoals, awayByPenalties}]
  func count(side: MatchSide): int =
    match.teams[side].goalsInTie + ord(match.decision in winners[side])
  side.count - side.other.count

func winner*(match: Match): MatchSide =
  ## Who goes on. If nobody is ahead, as when a trophy is shared, the away team counts as first.
  if match.leadOf(homeSide) > 0: homeSide else: awaySide

func isLevelOnTheDay*(match: Match): bool =
  match.teams[homeSide].goals == match.teams[awaySide].goals

func findConsequence*(game: Game; match: Match): Consequence =
  ## Leagues and groups have tables; in all else somebody wins, at the latest after a replay.
  const replays = {replay, extraTimeAndReplay}
  let (id, number) = (match.competition.get, match.round)
  let round = game.round(id, number)
  if game.isInTable(id, number): countsInTable
  elif round.leg == firstLeg or id in game.friendlies: staysOpen
  elif match.isLevelOnTheDay and round.afterDraw in replays: needsReplay
  elif game.isPlayoff(id, number): winsPlayoff
  elif game.isFinal(id, number): winsCup
  else: winsTie

func dayOfReplay*(game: Game; match: Match): Date =
  ## A Wednesday, a week or more from now. After a semi-final or a final it
  ## can be this week or even today, though nobody plays twice on a day: whoever arranges the match
  ## finds another day then.
  const daysToPrepare = 7
  let (id, number) = (match.competition.get, match.round)
  result = game.today.get
  if not game.round(id, number).isSemiFinal and not game.isFinal(id, number):
    result = result.daysLater(daysToPrepare)
  while result.weekday != wednesday: result = result.dayAfter
