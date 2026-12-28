## `hiscores.bin`: the best managers of all games, as the original keeps them.

import std/strutils
import ../sim/manager_tables
import bytes, texts

const
  count = 30
  size = 0xA4
  (nameAt, clubAt, pointsAt) = (0, 0x50, 0xA0)

func readText(data: string; start: int): string =
  data[start ..< data.find('\0', start)].decode

func readBestManagers*(data: string): seq[BestManager] =
  ## Those who are in it, the best first.
  result = @[]
  for number in 0 ..< count:
    let start = number * size
    result.add BestManager(name: data.readText(start + nameAt),
                           club: data.readText(start + clubAt),
                           points: int(data.read(start + pointsAt, int32)))
