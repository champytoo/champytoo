## The news of when clubs may change players.

import std/strutils
import ../sim/games
import ../sim/transfers/deadlines
import display

const texts: array[DeadlineNews, string] = [
  "Transfers involving clubs in $1 are now permitted again.",
  "The deadline for transfers involving clubs in $1 passes in two weeks.",
  "The deadline for transfers involving clubs in $1 passes at the end of today.",
  "The deadline for transfers involving clubs in $1 has now passed."]

func tellDeadline*(game: Game; country: ClubId; news: DeadlineNews): Message =
  Message(team: country, title: "Transfer Deadline",
          text: texts[news] % game.clubs[country].englishLongName)
