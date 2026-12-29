## What the player is told about the friendly matches of countries.

import ../sim/games
import display, languages, names

func tellAboutFriendlies*(game: Game; team: ClubId; opponents: seq[ClubId]): Message =
  ## Whom a country plays in a season.
  var list: seq[string]
  for opponent in opponents: list.add game.clubs[opponent].englishLongName
  let title = trCount(opponents.len, "{competition} Match", "{competition} Matches",
                      competition = game.competitions[game.famous[internationalFriendlies]].name)
  let text = trCount(opponents.len,
    "The Football Association has arranged for {team} to play a friendly match against " &
      "{opponents} during the coming season.",
    "The Football Association has arranged for {team} to play friendly matches against " &
      "{opponents} during the coming season.",
    team = game.clubs[team].englishLongName, opponents = list.joinNames)
  Message(team: team, title: title, text: text)
