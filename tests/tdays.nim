## Days that pass without a human manager, by the port's rules and by the original's: the same has
## to happen in all of the game.

import std/os
import days, match_days, pairs, states, suites

const
  dayCount = 3 ## enough for matches, transfers and new players in August
  busyMonths = ["1997-08", "1997-10", "1998-03"] ## as recorded by `season`

suite "days without a human manager":
  for month in busyMonths:
    test "go as in the original from " & month:
      let path = stateFolder / "season" / month
      if fileExists(path):
        let pair = newPair(path)
        pair.clearUnknowns
        for player in [pair.original, pair.port]: player.playDays(dayCount)
        pair.compareEverything(scratch = timesOfDay)
      else: skip()
