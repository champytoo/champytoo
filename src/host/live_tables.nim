## The tables of competitions, read out of the original's memory.

import std/options
import ../io/[layouts, records]
import ../sim/[lists, tables]
import guest_memory, layout

const
  tablesAt = 0x152698'u32.listed
  tableSize = 0x67B
  lineSize = 0x42
  linesAt = 8
  teamCountAt = 2
  competitionsAt = 0x172D08'u32.listed
  competitionSize = 0x7D4
  (groupsAt, firstTableAt, pointsPerWinAt) = (0x4F'u32, 0x51'u32, 0x52'u32)

func readTable(memory: GuestMemory; number: int): LeagueTable =
  let start = tablesAt + uint32(number * tableSize)
  let record = openRecord(memory.place(start, tableSize), tableSize, isWriting = false)
  record.exchange(result)
  result.lines.setLen(int(memory.read(start + teamCountAt, int8)))
  for i, line in result.lines.mpairs:
    let place = start + uint32(linesAt + i * lineSize)
    openRecord(memory.place(place, lineSize), lineSize, isWriting = false).exchange(line)

func readTableOf*(memory: GuestMemory; competition: CompetitionId; club: ClubId):
                  Option[LeagueTable] =
  ## The table of a competition that a club is in. In groups there is more than one.
  let start = competitionsAt + uint32(int(competition) * competitionSize)
  let first = int(memory.read(start + firstTableAt, int8))
  for number in first ..< first + int(memory.read(start + groupsAt, int8)):
    var table = memory.readTable(number)
    if table.findLine(club).isSome:
      table.pointsPerWin = int(memory.read(start + pointsPerWinAt, int8))
      return some(table)
