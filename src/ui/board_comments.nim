## What a board tells its manager about results, and everybody about one who retires.

import std/[options, strutils]
import ../sim/[games, teams]
import display, names

const
  boardMessage = "Board Message"
  associationMessage = "FA Message"

func titleFor(game: Game; team: ClubId): string =
  if game.isNational(team): associationMessage else: boardMessage

func commentOnResult*(game: Game; team: ClubId; change: int; match: string): Option[Message] =
  ## A match that changed what the board thinks of its manager. Of small changes it says nothing.
  const smallest = 200
  if change in -smallest ..< smallest: return
  let quality = if change < -600: "an abysmal"
                elif change < -400: "a very poor"
                elif change < -smallest: "a poor"
                elif change < 400: "a good"
                elif change < 600: "a very good"
                else: "a superb"
  some(Message(team: team, title: game.titleFor(team),
               text: "The $1 was $2 result." % [match, quality]))

func commentOnEvent*(game: Game; team: ClubId; change: int; event: string): Option[Message] =
  ## The same about something that a team has reached or missed.
  let mood = if change < -2500: "extremely disappointed"
             elif change < -1000: "very disappointed"
             elif change < -500: "disappointed"
             elif change < 500: return
             elif change < 1000: "pleased"
             elif change < 2500: "very pleased"
             else: "delighted"
  some(Message(team: team, title: game.titleFor(team), text: "We are $1 at $2." % [mood, event]))

func tellRetirement*(game: Game; team: ClubId): Message =
  ## A manager stops for good.
  let club = game.clubs[team]
  let manager = game.managers[club.manager.get]
  Message(team: team, title: manager.secondName & " Retires",
          text: ("$1 has resigned from his job as $2 manager, and retired from football. " &
            "$3 are now looking for a new manager.") % [
              manager.fullName, club.englishLongName, club.englishShortName])
