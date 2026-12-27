## What the player is told about the friendly matches of countries.

import std/strutils
import ../sim/games
import display, names

const arranged = "The Football Association has arranged for $# to play $# against $# during the " &
  "coming season."

func tellAboutFriendlies*(game: Game; team: ClubId; opponents: seq[ClubId]): Message =
  ## Whom a country plays in a season.
  let isOne = opponents.len == 1
  var list: seq[string]
  for opponent in opponents: list.add game.clubs[opponent].englishLongName
  let competition = game.competitions[game.famous[internationalFriendlies]].name
  Message(team: team, title: competition & (if isOne: " Match" else: " Matches"),
          text: arranged % [game.clubs[team].englishLongName,
                            if isOne: "a friendly match" else: "friendly matches", list.joinNames])
