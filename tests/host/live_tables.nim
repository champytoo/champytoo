## Changes to the tables of competitions and to who takes part in them, and questions about them
## that only the rules beside the running original ask.

import std/options
import io/layouts
import original_saves/[addresses, league_table_reader, original_memory, season_reader]
import sim/[games, tables, wage_limits]
export league_table_reader

const
  (isUsedAt, competitionAt, matchesAt) = (0'u32, 1'u32, 3)
  groupsAt = 0x4F'u32 ## in a competition
  tableCount = 80
  newsAt = 0x67A'u32
  clearedLines = 25

proc writeEntrants*(memory: OriginalMemory; competition: CompetitionId; teams: seq[ClubId]) =
  let start = competition.startOf
  memory.write(start + entrantCountAt, int8(teams.len))
  for i, team in teams: memory.write(start + entrantsAt + uint32(2 * i), int16(team))

func countGroups*(memory: OriginalMemory; competition: CompetitionId): int =
  int(memory.read(competition.startOf + groupsAt, int8))

func placeOfTables*(memory: OriginalMemory; competition: CompetitionId): MemoryPlace =
  (tablesAt + uint32(memory.findTable(competition, 0) * tableSize),
   memory.countGroups(competition) * tableSize)

proc clearTables*(memory: OriginalMemory; competition: CompetitionId) =
  ## Forget everything in the tables of a competition but their rules.
  for group in 0 ..< memory.countGroups(competition):
    let start = tablesAt + uint32(memory.findTable(competition, group) * tableSize)
    zeroMem(memory.place(start + linesAt, clearedLines * lineSize), clearedLines * lineSize)
    memory.write(start + newsAt, 0'u8)

proc shareOutTables*(memory: OriginalMemory; groups: openArray[int]) =
  ## Give each competition as many empty tables as it has groups, one after the other.
  zeroMem(memory.place(tablesAt, tableCount * tableSize), tableCount * tableSize)
  var next = 0
  for number, count in groups:
    if count > 0: memory.write(CompetitionId(number).startOf + firstTableAt, uint8(next))
    for _ in 1 .. count:
      let start = tablesAt + uint32(next * tableSize)
      memory.write(start + isUsedAt, 1'u8)
      memory.write(start + competitionAt, uint8(number))
      inc next

proc writeTable*(memory: OriginalMemory; competition: CompetitionId; group: int;
                 table: LeagueTable) =
  ## Keep a table with all its lines.
  let number = memory.findTable(competition, group)
  var fields = table
  memory.open(number, isWriting = true).exchange(fields)
  memory.write(tablesAt + uint32(number * tableSize) + teamCountAt, int8(table.lines.len))
  for i, line in fields.lines.mpairs:
    memory.openLine(number, i, isWriting = true).exchange(line)

func countMatches*(memory: OriginalMemory; division: Option[CompetitionId]): int =
  ## How many matches each team of a division plays. For clubs without one the original looks at
  ## what is before its first competition.
  let start = competitionsAt + uint32(int(division.get(CompetitionId(-1))) * competitionSize)
  let table = int(memory.read(start + firstTableAt, int8))
  int(memory.read(tablesAt + uint32(table * tableSize + matchesAt), int8))

func readTableOf*(memory: OriginalMemory; competition: CompetitionId; club: ClubId):
                  Option[LeagueTable] =
  ## The table of a competition that a club is in. In groups there is more than one.
  for group in 0 ..< memory.countGroups(competition):
    let table = memory.readTable(competition, group)
    if table.findLine(club).isSome: return some(table)
  none(LeagueTable)

func readStanding*(memory: OriginalMemory; game: Game; club: ClubId): Option[TablePlace] =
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
