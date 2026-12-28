## The tables of the pitch, against those that the original works out when it starts.

import host/computer
import original_saves/[addresses, original_memory]
import sim/matches/pitch
import sim/teams/formations
import player, states, suites

const
  presencesAt = 0xA07676'u32
  distancesAt = 0xA07C84'u32
  runLengthsAt = 0xA06EF4'u32

suite "pitch":
  let memory = restore(mainMenu).computer.memory

  proc read(table: uint32; row, column, rowLength: int): int =
    int(memory.read(table.listed + uint32(2 * (row * rowLength + column)), int16))

  test "who is where":
    for place in goalPlace .. lastPlace:
      for zone in low(Zone) .. high(Zone):
        check presence(place, zone, leansLeft = true) == presencesAt.read(place, zone, 25)

  test "how far it is":
    for start in low(Zone) .. high(Zone):
      for target in low(Zone) .. high(Zone):
        check distance(start, target) == distancesAt.read(start, target, 25)
    for place in goalPlace .. lastPlace:
      for run in goalPlace .. lastPlace:
        check runLength(place, run, leansLeft = true) == runLengthsAt.read(place, run, 31)
