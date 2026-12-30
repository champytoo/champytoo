## `hiscores.bin`: the best managers of all games, as the original keeps them.

import std/[strutils, unicode]
import ../sim/managers/manager_tables
import bytes, texts

const
  count = 30
  size = 0xA4
  textSize = 0x50
  (nameAt, clubAt, pointsAt) = (0, textSize, 2 * textSize)

func readText(data: string; start: int): string =
  ## Written by the original, or by ChampyToo, which keeps letters that the original does not have.
  let text = data[start ..< start + textSize].split('\0', maxsplit = 1)[0]
  if text.validateUtf8 < 0: text else: text.decode

func toField(text: string): string =
  ## A text with zeros behind it. One that is too long loses the letters that have no room.
  result = ""
  for letter in text.runes:
    if result.len + letter.size >= textSize: break
    result.add letter
  result = result.alignLeft(textSize, '\0')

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
    var record = manager.name.toField & manager.club.toField & repeat('\0', size - pointsAt)
    record.write pointsAt, int32(manager.points)
    result.add record
