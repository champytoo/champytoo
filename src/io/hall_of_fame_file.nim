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
  ## Those who are in it, the best first. An empty file has none.
  result = @[]
  for number in 0 ..< min(count, data.len div size):
    let start = number * size
    result.add BestManager(name: data.readText(start + nameAt),
                           club: data.readText(start + clubAt),
                           points: int(data.read(start + pointsAt, int32)))

func toFile*(best: seq[BestManager]): string =
  ## What the file is when they are in it.
  result = ""
  for manager in best:
    var record = manager.name.encode.alignLeft(clubAt, '\0') &
      manager.club.encode.alignLeft(pointsAt - clubAt, '\0') & repeat('\0', size - pointsAt)
    record.write pointsAt, int32(manager.points)
    result.add record
