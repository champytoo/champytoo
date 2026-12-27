## Which leagues a game can have.

import games

const
  fewestLeagues* = 1
  mostLeagues* = 3

func isPossible*(leagues: set[Country]): bool =
  ## Can a game be played with these leagues?
  leagues.len in fewestLeagues .. mostLeagues
