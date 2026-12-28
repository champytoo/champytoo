## A season of France, Italy and Spain with results that chance makes up, against the original's.
## It takes the original half a minute, so other leagues are in tests of their own.

import std/os
import fixture_walks, known_runs, made_up_seasons, remarkable_pasts, states, suites
import original_saves/original_memory
import sim/games except Player

suite "the competitions of France, Italy and Spain":
  comparedTest "go through a season after the World Cup, with a holder who is banned":
    # By this seed, Spain has reserves in a place to go up, and in the division that their first
    # team goes down to.
    let path = {france, italy, spain}.seasonsFolder / "1998-07-16"
    if fileExists(path):
      let season = newMadeUpSeason(path, 1998, seed = 28, hasTies = true,
                                   proc (memory: OriginalMemory) =
        memory.offerMoney
        memory.leaveTraces
        memory.weaken
        memory.letBannedWin
        memory.letChampionsWin
        memory.employ("Juventus", "Barcelona", "Italy"))
      season.playOn
      check season.pagesRead > 50
    else: skip()
