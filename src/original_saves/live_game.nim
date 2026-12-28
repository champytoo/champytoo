## The game in progress, read out of the original's memory as `sim/` knows it, and changes to it
## written back.

import ../io/[layouts, records]
import ../sim/[games, transfers]
import guest_memory, layout, live_clubs, live_facts, live_players, record_tables
export live_clubs, live_facts, live_players, record_tables

func placeOf*(id: CompetitionId): tuple[address: Address, size: int] =
  competitionTable.placeOf(int(id))

func refresh*(memory: GuestMemory; id: CompetitionId; competition: var Competition) =
  memory.open(competitionTable, int(id), isWriting = false).exchange(competition)

func readCompetition*(memory: GuestMemory; id: CompetitionId): Competition =
  memory.refresh(id, result)
  result.code = memory.text(competitionTable, int(id), 0)
  result.shortName = memory.text(competitionTable, int(id), 8)
  result.name = memory.text(competitionTable, int(id), 12)

func countCompetitions*(memory: GuestMemory): int = memory.count(competitionTable)

proc writeCompetition*(memory: GuestMemory; id: CompetitionId; competition: Competition) =
  var fields = competition
  memory.open(competitionTable, int(id), isWriting = true).exchange(fields)

func readList[Id, T](memory: GuestMemory; table: RecordTable;
                     readItem: proc (memory: GuestMemory; id: Id): T {.nimcall, noSideEffect.}):
                     List[Id, T] =
  let count = memory.count(table)
  result.items = newSeqOfCap[T](count)
  for number in 0 ..< count: result.add readItem(memory, Id(number))

func readGame*(memory: GuestMemory): Game =
  ## The whole game, as far as it is known. Changing it does not change the original.
  result.clubs = readList(memory, clubTable, readClub)
  result.players = readList(memory, playerTable, readPlayer)
  result.managers = readList(memory, managerTable, readManager)
  result.humans = readList(memory, humanTable, readHuman)
  result.competitions = readList(memory, competitionTable, readCompetition)
  result.clubsByName = memory.readClubsByName
  memory.readFacts(result)

func addMadeUpPlayer*(memory: GuestMemory; game: var Game; id: PlayerId) =
  ## Put a player behind all others in the list, unless he is in it anyway.
  if int(id) < memory.countPlayers: return
  if game.players.len <= int(id): game.players.items.setLen(int(id) + 1)
  game.players[id] = memory.readPlayer(id)

func addMadeUpPlayers*(memory: GuestMemory; game: var Game; team: ClubId) =
  ## Put those who are made up for a team behind all others in the list, if they wear its shirts.
  let count = game.players.len
  for shirt in game.clubs[team].shirts:
    if shirt.wearer.isSome and int(shirt.wearer.get) >= count:
      memory.addMadeUpPlayer(game, shirt.wearer.get)

func readTransfers*(memory: GuestMemory): seq[Transfer] =
  ## Every transfer of the last twelve months, as they came.
  result = @[]
  for number in 0 ..< int(memory.read(transferTable.count.listed, int16)):
    var transfer: Transfer
    memory.open(transferTable, number, isWriting = false).exchange(transfer)
    result.add transfer

proc forgetTransfers*(memory: GuestMemory; player: PlayerId) =
  ## Take all transfers of a player out of the list, where the last one comes to each free place.
  const playerAt = 4
  var count = memory.count(transferTable)
  proc place(number: int): pointer =
    memory.place(transferTable.start.listed + Address(number * transferTable.size),
                 transferTable.size)
  var number = 0
  while number < count:
    let start = transferTable.start.listed + Address(number * transferTable.size + playerAt)
    if memory.read(start, int16) == int16(player):
      dec count
      copyMem(place(number), place(count), transferTable.size)
    else: inc number
  memory.write(transferTable.count.listed, int16(count))

proc addTransfer*(memory: GuestMemory; transfer: Transfer; weekday: Weekday): bool =
  ## Put a transfer behind the others, and return whether there was room.
  const mostTransfers = 4000
  let number = memory.count(transferTable)
  if number >= mostTransfers: return false
  var (fields, day) = (transfer, ord(weekday) + 1)
  let record = memory.open(transferTable, number, isWriting = true)
  record.number 0, uint8, day
  record.exchange fields
  memory.write(transferTable.count.listed, int16(number + 1))
  true

proc forgetTransfers*(memory: GuestMemory; month: int) =
  ## Take those of a month off the list. The last ones come in their places.
  const monthAt = 2
  let count = memory.count(transferTable)
  var forgotten = 0
  for number in 0 ..< count:
    let (place, size) = transferTable.placeOf(number)
    if int(memory.read(place + monthAt, uint8)) != month: continue
    inc forgotten
    let last = transferTable.placeOf(count - forgotten).address
    memory.writeBytes(place, memory.readBytes(last, size))
  memory.write(transferTable.count.listed, int16(count - forgotten))
