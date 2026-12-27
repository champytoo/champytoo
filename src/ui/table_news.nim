## What is said about places in a table: to everybody when something is certain, and to a manager
## by the board.

import std/[options, strutils]
import ../sim/[games, teams]
import months

type TableEvent* = enum
  ## What can become certain before the last match, with the words for it.
  titleWon = "$# win the $# title"
  promotionWon = "$# win promotion"
  playoffPlaceWon = "$# secure a playoff place"
  relegated = "$# are relegated"
  nextStageReached = "$# qualify for the next stage"
  nextStageMissed = "$# fail to qualify for the next stage"

const
  boardMessage* = "Board Message"
  associationMessage = "FA Message"
  smallestNews = 500 ## A board says nothing about smaller changes of its confidence.
  seasonTitle = "Season $#"

func concernsPlayers*(game: Game; id: ClubId): bool =
  ## Is it the team of a person, or of a country whose leagues are played?
  game.isLedByHuman(id) or game.isNational(id) and game.isPlayed(id)

func titleOfSeason*(game: Game): string = seasonTitle % describeSeason(game.season)

func describe*(game: Game; event: TableEvent; id: ClubId; competition: CompetitionId): string =
  let club = game.clubs[id].englishLongName
  case event
  of titleWon: $event % [club, game.competitions[competition].shortName]
  of promotionWon .. nextStageMissed: $event % club

func describeMood(change: int): string =
  ## How a board feels about something that changed its confidence so much.
  if change < -2500: "We are extremely disappointed at $#."
  elif change < -1000: "We are very disappointed at $#."
  elif change < -500: "We are disappointed at $#."
  elif change < 1000: "We are pleased at $#."
  elif change < 2500: "We are very pleased at $#."
  else: "We are delighted at $#."

func describeVerdict*(change: int; reason: string): Option[string] =
  ## What a board says to its manager about something, if that is important enough.
  if change notin -smallestNews .. smallestNews - 1: some(change.describeMood % reason)
  else: none(string)

func titleOfVerdict*(game: Game; id: ClubId): string =
  if game.isNational(id): associationMessage else: boardMessage

func describePosition*(verdict: int): Option[string] =
  ## What a board says about the place in the league, from how content it is with it; nothing if
  ## the place is as expected.
  if verdict in 4500 .. 5499: return
  some((if verdict < 2500: "We are very disappointed with"
        elif verdict < 3500: "We expect a much higher league position."
        elif verdict < 5000: "We expect a higher league position."
        elif verdict < 6500: "We are satisfied with"
        elif verdict < 7500: "We are pleased with"
        elif verdict < 8500: "We are very pleased with"
        else: "We are delighted with") &
       (if verdict in 2500 .. 4999: "" else: " the current league position."))

func describeDismissal*(game: Game; id: ClubId; manager: string): string =
  ## What is announced when a team has sacked its manager.
  let team = game.clubs[id].englishLongName
  let decision = " it has been decided to terminate your " & team &
                 " manager's contract with immediate effect."
  (if not game.isLedByHuman(id): manager & " has been sacked as manager of " & team & "."
   elif game.isNational(id): "After a Football Association meeting," & decision
   else: "After an emergency board meeting," & decision) &
    " " & game.clubs[id].englishShortName & " are now looking for a new manager."
