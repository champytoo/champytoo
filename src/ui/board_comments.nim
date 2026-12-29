## What a board tells its manager about results, and everybody about one who retires.

import std/options
import ../sim/games
import display, languages, names, table_news

func commentOnResult*(game: Game; team: ClubId; change: int; match: string): Option[Message] =
  ## A match that changed what the board thinks of its manager. Of small changes it says nothing.
  const smallest = 200
  if change in -smallest ..< smallest: return
  let text = if change < -600: tr("The {match} was an abysmal result.", match = match)
             elif change < -400: tr("The {match} was a very poor result.", match = match)
             elif change < -smallest: tr("The {match} was a poor result.", match = match)
             elif change < 400: tr("The {match} was a good result.", match = match)
             elif change < 600: tr("The {match} was a very good result.", match = match)
             else: tr("The {match} was a superb result.", match = match)
  some(Message(team: team, title: game.titleOfVerdict(team), text: text))

func commentOnEvent*(game: Game; team: ClubId; change: int; event: string): Option[Message] =
  ## The same about something that a team has reached or missed.
  let verdict = change.describeVerdict(event)
  if verdict.isNone: return
  some(Message(team: team, title: game.titleOfVerdict(team), text: verdict.get))

func tellRetirement*(game: Game; team: ClubId): Message =
  ## A manager stops for good.
  let club = game.clubs[team]
  let manager = game.managers[club.manager.get]
  Message(team: team, title: tr("{manager} Retires", manager = manager.secondName),
          text: tr("{manager} has resigned from his job as {team} manager, and retired from " &
                   "football.", manager = manager.fullName, team = club.englishLongName) & " " &
                tr("{team} are now looking for a new manager.", team = club.englishShortName))
