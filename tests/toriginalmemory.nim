## What is read out of the original's memory, when the values are where the original has them.
##
## Needs nothing of the original.

import std/options
import io/season_layouts
import original_saves/[game_reader, history_reader, original_memory]
import sim/games
import suites

suite "the memory of the original":
  test "has the season of a club, and the best of all its seasons, in the record of the club":
    let memory = newOriginalMemory()
    let club = ClubId(7)
    for (start, year) in [(season_layouts.thisSeasonAt, 97), (allSeasonsAt, 95)]:
      memory.write(club.placeOf.address + uint32(start), int16(year))
    check memory.readSeason(club).league.season == some(1997)
    check memory.readBest(club).league.season == some(1995)
