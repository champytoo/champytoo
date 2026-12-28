## The end of a season, against the original's main routine.

import std/options
import original_saves/[addresses, original_memory]
import host/[computer, processor, stand_ins]
import leagues, match_days, pairs, player, states, suites, years

const
  giveAwards = 0x280AC'u32 ## of the year
  yearAt = 0xA4496F'u32.listed

suite "the end of a season":
  if findSeasonEnd().isSome:
    test "goes as in the original":
      let pair = newPair(findSeasonEnd().get, leadArsenal)
      pair.goThroughDays(clicks = 16)
      pair.compareLeagues(scratch = timesOfDay & awardScratch)

    test "ends for good after about thirty years":
      let pair = newPair(findSeasonEnd().get, proc (memory: OriginalMemory) =
        memory.leadArsenal
        memory.write(yearAt, 126'u8))
      for player in [pair.original, pair.port]: # Nobody is young then, and the original stops.
        player.computer.standInFor(giveAwards, proc (computer: Computer; registers: Registers):
                                                    int32 = 0)
      pair.goThroughDays(clicks = 5)
      for player in [pair.original, pair.port]:
        check player.pressLast(doneControl).reason == exited
  else:
    test "was not recorded": skip()
