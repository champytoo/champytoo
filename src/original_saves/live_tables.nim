## The tables of competitions and who takes part in them, in the original's memory.

import std/options
import ../io/[layouts, records]
import ../sim/[games, tables, wage_limits]
import guest_memory, layout, live_records

const
  tablesAt = 0x152698'u32.listed
  tableSize = 0x67B
  lineSize = 0x42
  linesAt = 8
  (isUsedAt, competitionAt, teamCountAt, matchesAt) = (0'u32, 1'u32, 2'u32, 3)
  tableCount = 80
  newsAt = 0x67A'u32
  clearedLines = 25
  competitionsAt = 0x172D08'u32.listed
  competitionSize = 0x7D4
  (groupsAt, firstTableAt, pointsPerWinAt) = (0x4F'u32, 0x51'u32, 0x52'u32)
  (entrantsAt, entrantCountAt) = (0x58'u32, 0x148'u32)

func placeOf(id: CompetitionId): Address =
  competitionsAt + uint32(int(id) * competitionSize)

func readEntrants*(memory: GuestMemory; competition: CompetitionId): seq[ClubId] =
  ## The teams that take part in a competition.
  let start = competition.placeOf
  result = @[]
  for i in 0 ..< int(memory.read(start + entrantCountAt, int8)):
    result.add ClubId(memory.read(start + entrantsAt + uint32(2 * i), int16))

proc writeEntrants*(memory: GuestMemory; competition: CompetitionId; teams: seq[ClubId]) =
  let start = competition.placeOf
  memory.write(start + entrantCountAt, int8(teams.len))
  for i, team in teams: memory.write(start + entrantsAt + uint32(2 * i), int16(team))

func open(memory: GuestMemory; table: int; isWriting: bool): Record =
  openRecord(memory.place(tablesAt + uint32(table * tableSize), tableSize), tableSize, isWriting)

func openLine(memory: GuestMemory; table, line: int; isWriting: bool): Record =
  let start = tablesAt + uint32(table * tableSize + linesAt + line * lineSize)
  openRecord(memory.place(start, lineSize), lineSize, isWriting)

func findTable*(memory: GuestMemory; competition: CompetitionId; group: int): int =
  ## Where a table of a competition is among all.
  int(memory.read(competition.placeOf + firstTableAt, int8)) + group

func countGroups*(memory: GuestMemory; competition: CompetitionId): int =
  int(memory.read(competition.placeOf + groupsAt, int8))

func placeOfTables*(memory: GuestMemory; competition: CompetitionId): MemoryPlace =
  (tablesAt + uint32(memory.findTable(competition, 0) * tableSize),
   memory.countGroups(competition) * tableSize)

proc clearTables*(memory: GuestMemory; competition: CompetitionId) =
  ## Forget everything in the tables of a competition but their rules.
  for group in 0 ..< memory.countGroups(competition):
    let start = tablesAt + uint32(memory.findTable(competition, group) * tableSize)
    zeroMem(memory.place(start + linesAt, clearedLines * lineSize), clearedLines * lineSize)
    memory.write(start + newsAt, 0'u8)

proc shareOutTables*(memory: GuestMemory; groups: openArray[int]) =
  ## Give each competition as many empty tables as it has groups, one after the other.
  zeroMem(memory.place(tablesAt, tableCount * tableSize), tableCount * tableSize)
  var next = 0
  for number, count in groups:
    if count > 0: memory.write(CompetitionId(number).placeOf + firstTableAt, uint8(next))
    for _ in 1 .. count:
      let start = tablesAt + uint32(next * tableSize)
      memory.write(start + isUsedAt, 1'u8)
      memory.write(start + competitionAt, uint8(number))
      inc next

func readTable*(memory: GuestMemory; competition: CompetitionId; group = 0): LeagueTable =
  ## A table of a competition. Those with groups have more than one.
  let number = memory.findTable(competition, group)
  memory.open(number, isWriting = false).exchange(result)
  let start = tablesAt + uint32(number * tableSize)
  result.lines.setLen(int(memory.read(start + teamCountAt, int8)))
  for i, line in result.lines.mpairs:
    memory.openLine(number, i, isWriting = false).exchange(line)
  result.pointsPerWin = int(memory.read(competition.placeOf + pointsPerWinAt, int8))

proc writeTable*(memory: GuestMemory; competition: CompetitionId; group: int;
                 table: LeagueTable) =
  ## Keep a table with all its lines.
  let number = memory.findTable(competition, group)
  var fields = table
  memory.open(number, isWriting = true).exchange(fields)
  memory.write(tablesAt + uint32(number * tableSize) + teamCountAt, int8(table.lines.len))
  for i, line in fields.lines.mpairs:
    memory.openLine(number, i, isWriting = true).exchange(line)

func countMatches*(memory: GuestMemory; division: Option[CompetitionId]): int =
  ## How many matches each team of a division plays. For clubs without one the original looks at
  ## what is before its first competition.
  let start = competitionsAt + uint32(int(division.get(CompetitionId(-1))) * competitionSize)
  let table = int(memory.read(start + firstTableAt, int8))
  int(memory.read(tablesAt + uint32(table * tableSize + matchesAt), int8))

func readTableOf*(memory: GuestMemory; competition: CompetitionId; club: ClubId):
                  Option[LeagueTable] =
  ## The table of a competition that a club is in. In groups there is more than one.
  for group in 0 ..< memory.countGroups(competition):
    let table = memory.readTable(competition, group)
    if table.findLine(club).isSome: return some(table)
  none(LeagueTable)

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
  none(TablePlace)
