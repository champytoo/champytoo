## What is said about places in a table: to everybody when something is certain, and to a manager
## by the board.

import std/options
import ../sim/[games, teams]
import languages, months

type TableEvent* = enum
  ## What can become certain before the last match.
  titleWon, promotionWon, playoffPlaceWon, relegated, nextStageReached, nextStageMissed

const
  boardMessage = english"Board Message"
  associationMessage = english"FA Message"
  smallestNews = 500 ## A board says nothing about smaller changes of its confidence.

func concernsPlayers*(game: Game; id: ClubId): bool =
  ## Is it the team of a person, or of a country whose leagues are played?
  game.isLedByHuman(id) or game.isNational(id) and game.isPlayed(id)

func titleOfSeason*(game: Game): string =
  tr("Season {season}", season = describeSeason(game.season))

func describe*(game: Game; event: TableEvent; id: ClubId; competition: CompetitionId): string =
  let team = game.clubs[id].englishLongName
  case event
  of titleWon: tr("{team} win the {division} title", team = team,
                  division = game.competitions[competition].shortName)
  of promotionWon: tr("{team} win promotion", team = team)
  of playoffPlaceWon: tr("{team} secure a playoff place", team = team)
  of relegated: tr("{team} are relegated", team = team)
  of nextStageReached: tr("{team} qualify for the next stage", team = team)
  of nextStageMissed: tr("{team} fail to qualify for the next stage", team = team)

func describeMood(change: int; reason: string): string =
  ## How a board feels about something that changed its confidence so much.
  if change < -2500: tr("We are extremely disappointed at {reason}.", reason = reason)
  elif change < -1000: tr("We are very disappointed at {reason}.", reason = reason)
  elif change < -500: tr("We are disappointed at {reason}.", reason = reason)
  elif change < 1000: tr("We are pleased at {reason}.", reason = reason)
  elif change < 2500: tr("We are very pleased at {reason}.", reason = reason)
  else: tr("We are delighted at {reason}.", reason = reason)

func describeVerdict*(change: int; reason: string): Option[string] =
  ## What a board says to its manager about something, if that is important enough.
  if change notin -smallestNews .. smallestNews - 1: some(change.describeMood(reason))
  else: none(string)

func titleOfVerdict*(game: Game; id: ClubId): string =
  if game.isNational(id): associationMessage.tr else: boardMessage.tr

func describePosition*(verdict: int): Option[string] =
  ## What a board says about the place in the league, from how content it is with it; nothing if
  ## the place is as expected.
  if verdict in 4500 .. 5499: return
  some(if verdict < 2500: tr"We are very disappointed with the current league position."
       elif verdict < 3500: tr"We expect a much higher league position."
       elif verdict < 5000: tr"We expect a higher league position."
       elif verdict < 6500: tr"We are satisfied with the current league position."
       elif verdict < 7500: tr"We are pleased with the current league position."
       elif verdict < 8500: tr"We are very pleased with the current league position."
       else: tr"We are delighted with the current league position.")

func describeDismissal*(game: Game; id: ClubId; manager: string): string =
  ## What is announced when a team has sacked its manager.
  let team = game.clubs[id].englishLongName
  let news = if not game.isLedByHuman(id):
    tr("{manager} has been sacked as manager of {team}.", manager = manager, team = team)
  elif game.isNational(id):
    tr("After a Football Association meeting, it has been decided to terminate your {team} " &
       "manager's contract with immediate effect.", team = team)
  else: tr("After an emergency board meeting, it has been decided to terminate your {team} " &
           "manager's contract with immediate effect.", team = team)
  news & " " & tr("{team} are now looking for a new manager.",
                  team = game.clubs[id].englishShortName)
