## Days that pass without a human manager, by the port's rules and by the original's: the same has
## to happen in all of the game.

import std/[os, times]
import host/[clock, computer, guest_memory, layout, original, processor]
import match_days, pairs, player, states, suites

const
  dayAt = 0xA4496C'u32.listed
  dayCount = 3 ## enough for matches, transfers and new players in August
  busyMonths = ["1997-08", "1997-10", "1998-03"] ## as recorded by `season`
  step = initDuration(milliseconds = 100)
  developPlayerAt = 0x8A9A0'u32
  leftoverSize = 0x80 ## more than all that this routine has on the stack

proc clearLeftovers(computer: Computer) =
  ## How good a player of 27 to 30 can become depends in the original on what is left on the stack,
  ## as it forgets to set a number for that age. Let it find the same in both.
  computer.onReaching(developPlayerAt, proc (computer: Computer) =
    zeroMem(computer.memory.place(computer.processor[esp] - leftoverSize, leftoverSize),
            leftoverSize))

proc playDays(player: Player; count: int) =
  ## Go on for some days, up to the first moment of the last one.
  let original = player.original
  var day = player.computer.memory.read(dayAt, uint8)
  var left = count
  player.computer.clearLeftovers
  player.computer.clock.setStep(step)
  player.computer.onRequest = proc (computer: Computer) =
    let now = computer.memory.read(dayAt, uint8)
    if now == day: return
    day = now
    dec left
    if left == 0: computer.whenAnswered(proc () = original.pause)
  player.wait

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
