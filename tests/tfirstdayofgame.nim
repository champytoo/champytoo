## The first day of a new game by the port, on which everybody gets what the files do not say and
## the clubs plan whom they want, against the original's.

import sim/games
import mode/game_shelf
import new_games, pairs, suites

suite "the first day of a new game":
  test "is the original's":
    let pair = newStartingPair()
    check pair.findDifferenceInLoading({england, germany}, last = beginGame) == ""
    pair.close
