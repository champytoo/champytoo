## Days that pass without a human manager, by the port's rules and by the original's: the same has
## to happen in all of the game.

import std/os
import host/computer
import days, match_days, pairs, player, states, suites

const
  (hidePointer, showPointer) = (0x13570'u32, 0x13714'u32)
  dayCount = 3 ## enough for matches, transfers and new players in August
  busyMonths = ["1997-08", "1997-10", "1998-03"] ## as recorded by `season`

proc drawPointerAnew(player: Player) =
  ## The original looks after the pointer whenever it asks how good a club is, and the port does
  ## not. Do it now in both, so that the same part of the screen was drawn on last.
  let computer = player.computer
  player.perform(proc () =
    for routine in [hidePointer, showPointer]: computer.call(routine, noRegisters))

suite "days without a human manager":
  for month in busyMonths:
    test "go as in the original from " & month:
      let path = stateFolder / "season" / month
      if fileExists(path):
        let pair = newPair(path)
        pair.clearUnknowns
        for player in [pair.original, pair.port]:
          player.playDays(dayCount)
          player.drawPointerAnew
        pair.compareEverything(scratch = timesOfDay)
      else: skip()
