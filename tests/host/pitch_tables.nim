## The numbers about the pitch that the original's matches look up, put into its memory.

import original_saves/[addresses, original_memory]
import sim/[formations, pitch]

const
  presencesAt = 0xA07676'u32
  distancesAt = 0xA07C84'u32
  runLengthsAt = 0xA06EF4'u32

proc writePitch*(memory: OriginalMemory) =
  proc write(table: Address; row, column, rowLength, value: int) =
    memory.write(table.listed + Address(2 * (row * rowLength + column)), int16(value))
  for place in goalPlace .. lastPlace:
    for zone in low(Zone) .. high(Zone):
      presencesAt.write(place, zone, high(Zone) + 1, presence(place, zone))
    for run in goalPlace .. lastPlace:
      runLengthsAt.write(place, run, lastPlace + 1, runLength(place, run))
  for start in low(Zone) .. high(Zone):
    for target in low(Zone) .. high(Zone):
      distancesAt.write(start, target, high(Zone) + 1, distance(start, target))
