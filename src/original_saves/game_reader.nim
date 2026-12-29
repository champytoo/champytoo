## The game in the original's memory, as `sim/` knows it: its clubs, players and deals.

import ../io/[layouts, records, season_layouts, texts]
import ../sim/games
import ../sim/players/habits
import ../sim/transfers/[deals, transfers]
import fact_reader, original_memory

export fact_reader

# --- Record tables ---
# Where the original keeps its lists of records.

type
  RecordTable* = object
    ## Where the original keeps all records of a kind.
    start*: Address
    size*: int ## of a record
    count*: Address ## where the number of records is

const
  clubTable* = RecordTable(start: 0x585260, size: 0x5BA, count: 0xA3AF6A)
  managerTable* = RecordTable(start: 0x1EFDB0, size: 0x27, count: 0xA3AF30)
  humanTable* = RecordTable(start: 0x18BBC8, size: 0x11FB, count: 0xA4495A)
  playerTable* = RecordTable(start: 0x1F3DE0, size: 0x168, count: 0xA3AF32)
  competitionTable* = RecordTable(start: 0x172D08, size: 0x7D4, count: 0xA3AF2C)
  transferTable* = RecordTable(start: 0xF9850, size: 0x15, count: 0xA3AF26)

func placeOf*(table: RecordTable; number: int): tuple[address: Address; size: int] =
  (table.start.listed + Address(number * table.size), table.size)

func open*(memory: OriginalMemory; table: RecordTable; number: int; isWriting: bool): Record =
  ## A record of a table.
  let (start, size) = table.placeOf(number)
  openRecord(memory.place(start, size), size, isWriting)

func text*(memory: OriginalMemory; table: RecordTable; number: int; offset: Address): string =
  ## The text whose address is in a record.
  let start = table.start.listed + Address(number * table.size)
  memory.readText(memory.read(start + offset, Address)).decode

func count*(memory: OriginalMemory; table: RecordTable): int =
  ## How many records a table has.
  if table == humanTable: int(memory.read(table.count.listed, uint8))
  else: int(memory.read(table.count.listed, int16))

# --- Club reader ---
# The clubs in the original's memory and those who lead them, as `game_reader.nim` has the
# players.

const
  clubsByNameAt = 0x1E8EC0'u32
  hasMadeUpAt = 0xA0572C'u32.listed ## one byte for each club

func placeOf*(id: ClubId): tuple[address: Address; size: int] = clubTable.placeOf(int(id))

func placeOf*(id: ManagerId): tuple[address: Address; size: int] = managerTable.placeOf(int(id))

func placeOf*(id: HumanId): tuple[address: Address; size: int] = humanTable.placeOf(int(id))

func countClubs*(memory: OriginalMemory): int = memory.count(clubTable)

func listClubsWithMadeUp*(memory: OriginalMemory): seq[ClubId] =
  ## The clubs that players were made up for.
  let clubCount = memory.countClubs
  let marks = memory.view(hasMadeUpAt, clubCount, bool)
  result = @[]
  for number in 0 ..< clubCount:
    if marks[number]: result.add ClubId(number)

func listHumans*(memory: OriginalMemory): seq[HumanId] =
  ## All the people who play.
  result = @[]
  for number in 0 ..< memory.count(humanTable): result.add HumanId(number)

func refresh*(memory: OriginalMemory; id: ClubId; club: var Club) =
  memory.open(clubTable, int(id), isWriting = false).exchange(club)

func refresh*(memory: OriginalMemory; id: ManagerId; manager: var Manager) =
  memory.open(managerTable, int(id), isWriting = false).exchange(manager)

func refresh*(memory: OriginalMemory; id: HumanId; human: var Human) =
  memory.open(humanTable, int(id), isWriting = false).exchange(human)

func refreshGround*(memory: OriginalMemory; id: ClubId; club: var Club) =
  ## Read where a club plays, which `refresh` leaves out like all names.
  club.town = memory.text(clubTable, int(id), 20)
  club.ground = memory.text(clubTable, int(id), 24)

func readClub*(memory: OriginalMemory; id: ClubId): Club =
  memory.refresh(id, result)
  result.shortName = memory.text(clubTable, int(id), 0)
  result.longName = memory.text(clubTable, int(id), 4)
  result.englishShortName = memory.text(clubTable, int(id), 8)
  result.englishLongName = memory.text(clubTable, int(id), 12)
  result.nationality = memory.text(clubTable, int(id), 16)
  memory.refreshGround(id, result)

func readManager*(memory: OriginalMemory; id: ManagerId): Manager =
  memory.refresh(id, result)
  result.firstName = memory.text(managerTable, int(id), 0)
  result.secondName = memory.text(managerTable, int(id), 4)

func readHuman*(memory: OriginalMemory; id: HumanId): Human =
  memory.refresh(id, result)

func readClubsByName*(memory: OriginalMemory): seq[ClubId] =
  ## All clubs in the order of their names.
  result = @[]
  for i in 0 ..< memory.count(clubTable):
    result.add ClubId(memory.read(clubsByNameAt.listed + Address(2 * i), int16))

# --- Player reader ---
# The players in the original's memory.

const
  mostPlayers* = 10_000 ## with those who are made up
  isUsedAt* = 0x1EA0B8'u32.listed ## a byte for each of them

func placeOf*(id: PlayerId): tuple[address: Address; size: int] = playerTable.placeOf(int(id))
  ## The stretch of memory with a player's record.

func refresh*(memory: OriginalMemory; id: PlayerId; player: var Player) =
  ## Read all of a player but his names, which take longest. The same for the others below.
  memory.open(playerTable, int(id), isWriting = false).exchange(player)
  player.isMadeUp = int(id) >= memory.count(playerTable)

func readPlayer*(memory: OriginalMemory; id: PlayerId): Player =
  ## One player, also one of those who are made up for a while and not in the list.
  memory.refresh(id, result)
  result.firstName = memory.text(playerTable, int(id), 0)
  result.secondName = memory.text(playerTable, int(id), 4)

func isUsed*(memory: OriginalMemory; id: PlayerId): bool =
  ## Is it the number of somebody? It can be one who was made up for a team.
  memory.read(isUsedAt + Address(int(id)), uint8) != 0

func nameAddresses*(memory: OriginalMemory; id: PlayerId | ManagerId):
                    tuple[first, family: Address] =
  ## Where the texts of somebody's names are.
  let (start, _) = id.placeOf
  (memory.read(start, Address), memory.read(start + 4, Address))

func readHabits*(memory: OriginalMemory; id: PlayerId): Habits =
  memory.open(playerTable, int(id), isWriting = false).exchange(result)

# --- Deal reader ---
# The deals about players in the original's memory.

type Row* = object
  ## Records of the same kind one behind the other.
  start*: Address
  size*: int ## of a record

const
  dealRow = Row(start: 0xA08168'u32, size: 0x341)
  dealCount* = 0xA3AF24'u32.listed

func `[]`*(row: Row; number: int): Address = row.start.listed + Address(number * row.size)

func open*(memory: OriginalMemory; number: int; isWriting: bool): Record =
  openRecord(memory.place(dealRow[number], dealRow.size), dealRow.size, isWriting)

func countDeals*(memory: OriginalMemory): int = int(memory.read(dealCount, int16))

func readDeal*(memory: OriginalMemory; number: int): Deal =
  memory.open(number, isWriting = false).exchange(result)

func readDeals*(memory: OriginalMemory): seq[Deal] =
  ## All that are going on, in the order in which they began.
  result = @[]
  for number in 0 ..< memory.countDeals: result.add memory.readDeal(number)

# --- Game reader ---
# The game in the original's memory, as `sim/` knows it.

func placeOf*(id: CompetitionId): tuple[address: Address; size: int] =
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
