## The news of when clubs may change players.

import ../sim/games
import ../sim/transfers/deadlines
import display, languages

func tellDeadline*(game: Game; country: ClubId; news: DeadlineNews): Message =
  let name = game.clubs[country].englishLongName
  let text = case news
    of reopened:
      tr("Transfers involving clubs in {country} are now permitted again.", country = name)
    of twoWeeksLeft:
      tr("The deadline for transfers involving clubs in {country} passes in two weeks.",
         country = name)
    of lastDay:
      tr("The deadline for transfers involving clubs in {country} passes at the end of today.",
         country = name)
    of passed: tr("The deadline for transfers involving clubs in {country} has now passed.",
                  country = name)
  Message(team: country, title: tr"Transfer Deadline", text: text)
