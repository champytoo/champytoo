## The original's hall of fame.

import std/strutils
import ../io/texts
import ../sim/manager_tables
import guest_memory, layout

const
  start = 0x1CF4E8'u32.listed
  count = 30
  size = 0xA4
  clubAt = 0x50'u32
  pointsAt = 0xA0'u32

proc readBestManagers*(memory: GuestMemory): seq[BestManager] =
  ## Those who are in it, the best first.
  for number in 0 ..< count:
    let place = start + Address(number * size)
    result.add BestManager(name: memory.readText(place).decode,
                           club: memory.readText(place + clubAt).decode,
                           points: int(memory.read(place + pointsAt, int32)))

proc writeBestManagers*(memory: GuestMemory; best: seq[BestManager]) =
  for number, manager in best:
    let place = start + Address(number * size)
    memory.writeBytes(place, manager.name.encode.alignLeft(int(clubAt), '\0'))
    memory.writeBytes(place + clubAt, manager.club.encode.alignLeft(int(pointsAt - clubAt), '\0'))
    memory.write(place + pointsAt, int32(manager.points))
