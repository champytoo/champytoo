## The game in the original's memory, as `sim/` knows it.

import ../io/layouts
import ../sim/games
import ../sim/transfers/transfers
import addresses, club_reader, fact_reader, original_memory, player_reader, record_tables
export club_reader, fact_reader, player_reader, record_tables

func placeOf*(id: CompetitionId): tuple[address: Address, size: int] =
  competitionTable.placeOf(int(id))

func refresh*(memory: OriginalMemory; id: CompetitionId; competition: var Competition) =
  memory.open(competitionTable, int(id), isWriting = false).exchange(competition)

func readCompetition*(memory: OriginalMemory; id: CompetitionId): Competition =
  memory.refresh(id, result)
  result.code = memory.text(competitionTable, int(id), 0)
  result.shortName = memory.text(competitionTable, int(id), 8)
  result.name = memory.text(competitionTable, int(id), 12)

func readList[Id, T](memory: OriginalMemory; table: RecordTable;
                     readItem: proc (memory: OriginalMemory; id: Id): T {.nimcall, noSideEffect.}):
                     List[Id, T] =
  let count = memory.count(table)
  result.items = newSeqOfCap[T](count)
  for number in 0 ..< count: result.add readItem(memory, Id(number))

func readGame*(memory: OriginalMemory): Game =
  ## The whole game, as far as it is known. Changing it does not change the original.
  result.clubs = readList(memory, clubTable, readClub)
  result.players = readList(memory, playerTable, readPlayer)
  result.managers = readList(memory, managerTable, readManager)
  result.humans = readList(memory, humanTable, readHuman)
  result.competitions = readList(memory, competitionTable, readCompetition)
  result.clubsByName = memory.readClubsByName
  memory.readFacts(result)

func readTransfers*(memory: OriginalMemory): seq[Transfer] =
  ## Every transfer of the last twelve months, as they came.
  result = @[]
  for number in 0 ..< int(memory.read(transferTable.count.listed, int16)):
    var transfer: Transfer
    memory.open(transferTable, number, isWriting = false).exchange(transfer)
    result.add transfer
