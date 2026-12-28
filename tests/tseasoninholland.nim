## Seasons of the Netherlands, Belgium and Portugal with results that chance makes up, against the
## original's. They take the original a minute, so other leagues are in tests of their own.

import std/os
import fixture_walks, known_runs, made_up_seasons, remarkable_pasts, states, suites
import original_saves/original_memory
import sim/games except Player

const folder = seasonsFolder({netherlands, belgium, portugal})

suite "the competitions of the Netherlands, Belgium and Portugal":
  comparedTest "go through a season after the European Championship":
    # By this seed, one of the clubs in the Dutch playoffs stays up, one goes up and one goes down.
    let path = folder / "2000-07-16"
    if fileExists(path):
      let season = newMadeUpSeason(path, 2000, seed = 1, prepare = proc (memory: OriginalMemory) =
        memory.employ("Ajax", "Anderlecht", "Belgium"))
      season.playOn
      check season.pagesRead > 50
    else: skip()

  comparedTest "go through a season with a World Cup that the holders are the hosts of":
    let path = folder / "2000-07-16"
    if fileExists(path):
      let season = newMadeUpSeason(path, 2005, seed = 50, hasTies = true,
                                   proc (memory: OriginalMemory) =
        memory.offerMoney
        memory.leaveTraces
        memory.letHostWin
        memory.letQualifiersBegin
        memory.appointHosts
        memory.appointChampions(first = 3))
      season.playOn
      check season.pagesRead > 50
    else: skip()
