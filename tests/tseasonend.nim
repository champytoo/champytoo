## The end of a season, against the original's main routine.

import std/[options, os]
import original_saves/[addresses, original_memory]
import host/[computer, disk, original, processor, snapshot, stand_ins]
import comparison, days, leagues, match_days, pairs, player, states, suites, years

const
  giveAwards = 0x280AC'u32 ## of the year
  saveClub = 0x3BFFC'u32 ## called once for each club while the books are closed
  yearAt = 0xA4496F'u32.listed

proc closeBooksTwice(start: string) =
  ## Without a stop, and with a new start on the way.
  let path = newFolder() / "books"
  let player = restoreFrom(start)
  let clubs = new int
  player.computer.onReaching(saveClub, proc (computer: Computer) =
    inc clubs[]
    if clubs[] == 100: computer.saveSnapshot(player.original.program, path))
  let other = newPlayer()
  let all = player.countCareers
  for player in [player, other]:
    player.closeFewCareers(all)
    player.stopTime
  player.playDays(1)
  other.computer.restoreSnapshot(path)
  other.playDays(1)
  check firstDifference(player, other) == ""
  for name in player.computer.disk.writtenFiles:
    check player.computer.disk.readWritten(name) == other.computer.disk.readWritten(name)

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

    test "goes on in the middle of the books": closeBooksTwice(findSeasonEnd().get)
  else:
    test "was not recorded": skip()
