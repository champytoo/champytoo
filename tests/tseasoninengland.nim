## Seasons of England, Scotland and Germany with results that chance makes up, against the
## original's. They take the original a minute, so other leagues are in tests of their own.

import std/os
import fixture_walks, known_runs, made_up_seasons, remarkable_pasts, states, suites
import original_saves/original_memory
import sim/games except Player

const folder = seasonsFolder({england, scotland, germany})

suite "the competitions of England, Scotland and Germany":
  comparedTest "go through a season with a European Championship":
    # By this seed, one team too many qualifies for the European Championship.
    let path = folder / "1999-07-16"
    if fileExists(path):
      let season = newMadeUpSeason(path, 1999, seed = 1, prepare = proc (memory: OriginalMemory) =
        memory.letSmallClubWin(faCup, englishThird)
        memory.employ("Arsenal", "Celtic", "England"))
      season.playOn
      check season.pagesRead > 50
    else: skip()

  comparedTest "go through a season with a World Cup":
    let path = folder / "1997-07"
    if fileExists(path):
      let season = newMadeUpSeason(path, 1997, seed = 2, prepare = proc (memory: OriginalMemory) =
        memory.offerMoney
        memory.leaveTraces
        memory.appointHosts
        memory.appointChampions(first = 3))
      season.playOn
      check season.pagesRead > 50
    else: skip()
