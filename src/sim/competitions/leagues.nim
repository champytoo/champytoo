## Which leagues a game can have.

import ../games

const leaguesInOriginal* = 3 ## The original has no room for more in one game.

func countLeagues*(game: Game): int =
  ## Of how many countries the leagues are played.
  result = 0
  for league in game.leagues: result += ord(league.isPlayed)
