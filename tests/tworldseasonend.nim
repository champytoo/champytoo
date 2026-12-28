## The end of a season in a world, against the hosted game.

import std/[options, os]
import original_saves/original_memory
import host/[computer, processor, stand_ins]
import offices/[own_people, own_season_end]
import season_ends, pairs, states, suites, world_days
from walks import appoint, brentford, chelsea

const
  endSeason = 0x46F38'u32
  showProgress = 0x184E4'u32
  everydayPrices = 1.0
  oldMistakes = {forgottenPrime, strangersSkills}

proc compareEnd(path: string; prepare: proc (memory: OriginalMemory) = nil): int {.discardable.} =
  ## Returns how many pages there were. There is no bar for how far the work is. The original alone
  ## takes ten times as long for this: `world_beside.nim` compares with it.
  let days = newWorldDays(path, hosted = portToCompare, prepare = proc (memory: OriginalMemory) =
    memory.clearSpareRecord
    if prepare != nil: memory.prepare)
  days.hosted.standInFor(showProgress, proc (computer: Computer; registers: Registers): int32 = 0)
  let people = newPeople(days.world, days.display, oldMistakes)
  result = days.compareStep("the end of the season", endSeason, proc () = people.endSeason)
  days.close

suite "the end of a season in a world":
  test "is that of the original when nobody plays":
    if findSeasonEnd().isNone: skip()
    else: compareEnd(findSeasonEnd().get)

  test "is that of the original when people play":
    check compareEnd(seasonFolder / "1998-06", proc (memory: OriginalMemory) =
      memory.varyManagers(seasonsBegun = 3)
      memory.varyClubs(everydayPrices)
      memory.appoint(chelsea, 0)
      memory.appoint(brentford, 1)) > 5

  test "is that of the original with other leagues":
    let path = {netherlands, belgium, portugal}.seasonsFolder / "1998-07"
    if not fileExists(path): skip()
    else: compareEnd(path, proc (memory: OriginalMemory) = memory.varyManagers(seasonsBegun = 1))
