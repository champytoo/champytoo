## The original's hall of fame.

import ../io/hall_of_fame_file
import ../original_saves/[guest_memory, layout]
import ../sim/manager_tables

const
  start = 0x1CF4E8'u32.listed
  size = 0x1338

proc readBestManagers*(memory: GuestMemory): seq[BestManager] =
  ## Those who are in it, the best first.
  memory.readBytes(start, size).readBestManagers

proc writeBestManagers*(memory: GuestMemory; best: seq[BestManager]) =
  memory.writeBytes(start, best.toFile)
