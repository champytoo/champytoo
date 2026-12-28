## The original's hall of fame.

import io/hall_of_fame_file
import original_saves/[addresses, original_memory]
import sim/manager_tables

const
  start = 0x1CF4E8'u32.listed
  size = 0x1338

proc readBestManagers*(memory: OriginalMemory): seq[BestManager] =
  ## Those who are in it, the best first.
  memory.readBytes(start, size).readBestManagers

proc writeBestManagers*(memory: OriginalMemory; best: seq[BestManager]) =
  memory.writeBytes(start, best.toFile)
