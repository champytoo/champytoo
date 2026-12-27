## The tables of competitions and who takes part in them, read out of the original's memory.

import std/options
import ../io/[layouts, records]
import ../sim/[games, tables, wage_limits]
import guest_memory, layout, live_records

const
  tablesAt = 0x152698'u32.listed
  tableSize = 0x67B
  lineSize = 0x42
  linesAt = 8
  teamCountAt = 2
  matchesAt = 3
  competitionsAt = 0x172D08'u32.listed
  competitionSize = 0x7D4
  (groupsAt, firstTableAt, pointsPerWinAt) = (0x4F'u32, 0x51'u32, 0x52'u32)
  (entrantsAt, entrantCountAt) = (0x58'u32, 0x148'u32)

func placeOf(id: CompetitionId): Address =
  competitionsAt + uint32(int(id) * competitionSize)

func readEntrants*(memory: GuestMemory; competition: CompetitionId): seq[ClubId] =
  ## The teams that take part in a competition.
  let start = competition.placeOf
  for i in 0 ..< int(memory.read(start + entrantCountAt, int8)):
    result.add ClubId(memory.read(start + entrantsAt + uint32(2 * i), int16))

func readTable(memory: GuestMemory; number: int): LeagueTable =
  let start = tablesAt + uint32(number * tableSize)
  let record = openRecord(memory.place(start, tableSize), tableSize, isWriting = false)
  record.exchange(result)
  result.lines.setLen(int(memory.read(start + teamCountAt, int8)))
  for i, line in result.lines.mpairs:
    let place = start + uint32(linesAt + i * lineSize)
    openRecord(memory.place(place, lineSize), lineSize, isWriting = false).exchange(line)

func countMatches*(memory: GuestMemory; division: Option[CompetitionId]): int =
  ## How many matches each team of a division plays. For clubs without one the original looks at
  ## what is before its first competition.
  let start = competitionsAt + uint32(int(division.get(CompetitionId(-1))) * competitionSize)
  let table = int(memory.read(start + firstTableAt, int8))
  int(memory.read(tablesAt + uint32(table * tableSize + matchesAt), int8))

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

func readStanding*(memory: GuestMemory; game: Game; club: ClubId): Option[TablePlace] =
  ## Where a club is in its division, if it is in the table of one.
  let division = game.clubs[club].division
  if division.isNone: return
  let table = memory.readTableOf(division.get, club)
  if table.isNone: return
  for place, line in table.get.lines:
    if line.club == club:
      return some(TablePlace(matches: table.get.matches, played: line.played, place: place,
                             expected: memory.readExpectedPlace(club, division.get)))
