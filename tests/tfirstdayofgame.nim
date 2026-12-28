## The first day of a new game by the port, on which everybody gets what the files do not say and
## the clubs plan whom they want, against the original's.

import sim/games
import mode/game_shelf
import known_runs, new_games, pairs, suites

suite "the first day of a new game":
  comparedTest "is the original's":
    # In the second game somebody without a club becomes as good as an injured player was.
    for leagues in [{england, germany}, {england, germany, italy}]:
      checkpoint $leagues
      let pair = newStartingPair()
      check pair.findDifferenceInLoading(leagues, last = beginGame) == ""
      pair.close
