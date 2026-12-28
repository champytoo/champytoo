## The tables of competitions and who takes part in them, in the original's memory.

import ../io/[layouts, records]
import ../sim/games
import ../sim/competitions/tables
import addresses, original_memory

const
  tablesAt* = 0x152698'u32.listed
  tableSize* = 0x67B
  lineSize* = 0x42
  linesAt* = 8
  teamCountAt* = 2'u32
  competitionsAt* = 0x172D08'u32.listed
  competitionSize* = 0x7D4
  (firstTableAt*, pointsPerWinAt) = (0x51'u32, 0x52'u32)
  (entrantsAt*, entrantCountAt*) = (0x58'u32, 0x148'u32)

func startOf*(id: CompetitionId): Address =
  competitionsAt + uint32(int(id) * competitionSize)

func readEntrants*(memory: OriginalMemory; competition: CompetitionId): seq[ClubId] =
  ## The teams that take part in a competition.
  let start = competition.startOf
  result = @[]
  for i in 0 ..< int(memory.read(start + entrantCountAt, int8)):
    result.add ClubId(memory.read(start + entrantsAt + uint32(2 * i), int16))

func open*(memory: OriginalMemory; table: int; isWriting: bool): Record =
  openRecord(memory.place(tablesAt + uint32(table * tableSize), tableSize), tableSize, isWriting)

func openLine*(memory: OriginalMemory; table, line: int; isWriting: bool): Record =
  let start = tablesAt + uint32(table * tableSize + linesAt + line * lineSize)
  openRecord(memory.place(start, lineSize), lineSize, isWriting)

func findTable*(memory: OriginalMemory; competition: CompetitionId; group: int): int =
  ## Where a table of a competition is among all.
  int(memory.read(competition.startOf + firstTableAt, int8)) + group

func readTable*(memory: OriginalMemory; competition: CompetitionId; group = 0): LeagueTable =
  ## A table of a competition. Those with groups have more than one.
  let number = memory.findTable(competition, group)
  memory.open(number, isWriting = false).exchange(result)
  let start = tablesAt + uint32(number * tableSize)
  result.lines.setLen(int(memory.read(start + teamCountAt, int8)))
  for i, line in result.lines.mpairs:
    memory.openLine(number, i, isWriting = false).exchange(line)
  result.pointsPerWin = int(memory.read(competition.startOf + pointsPerWinAt, int8))
