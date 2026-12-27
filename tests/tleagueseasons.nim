## The first day of a season for all leagues and cups by the port's rules: the same teams, days and
## matches as in the original.

import std/os
import sim/games except Player
import cup_days, leagues, pairs, states, suites

const
  dispatchAt = 0x31EE0'u32 ## gives each competition its day
  seasons = [
    # In other years, other days are holidays, and the 7th of January is a Sunday or a Saturday.
    (leagues: {france, italy, spain}, snapshot: "1998-07-16", year: 1998),
    (leagues: {netherlands, belgium, portugal}, snapshot: "2000-07-16", year: 2000),
    (leagues: {england, scotland, germany}, snapshot: "2000-07-16", year: 2005)]

suite "the first day of a season":
  for (countries, snapshot, year) in seasons:
    test "gives the same matches to the leagues of " & $countries & " in the year " & $year:
      let path = countries.seasonsFolder / snapshot
      if fileExists(path):
        let pair = newLeaguePair(path)
        for player in [pair.original, pair.port]: player.setSeason(year)
        pair.goThrough(dispatchAt, "the first day of " & $year)
        pair.compareLeagues
      else: skip()
