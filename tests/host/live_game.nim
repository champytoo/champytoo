## The game in the memory of the running original. `game_reader.nim` reads all of it; here, and in
## the modules for clubs, facts and players, are changes to it.

import io/[layouts, records]
import original_saves/[addresses, game_reader, original_memory, record_tables]
import sim/[games, transfers]
import live_clubs, live_facts, live_players
export game_reader, live_clubs, live_facts, live_players

func countCompetitions*(memory: OriginalMemory): int = memory.count(competitionTable)

proc writeCompetition*(memory: OriginalMemory; id: CompetitionId; competition: Competition) =
  var fields = competition
  memory.open(competitionTable, int(id), isWriting = true).exchange(fields)

func addMadeUpPlayer*(memory: OriginalMemory; game: var Game; id: PlayerId) =
  ## Put a player behind all others in the list, unless he is in it anyway.
  if int(id) < memory.countPlayers: return
  if game.players.len <= int(id): game.players.items.setLen(int(id) + 1)
  game.players[id] = memory.readPlayer(id)

func addMadeUpPlayers*(memory: OriginalMemory; game: var Game; team: ClubId) =
  ## Put those who are made up for a team behind all others in the list, if they wear its shirts.
  let count = game.players.len
  for shirt in game.clubs[team].shirts:
    if shirt.wearer.isSome and int(shirt.wearer.get) >= count:
      memory.addMadeUpPlayer(game, shirt.wearer.get)

proc forgetTransfers*(memory: OriginalMemory; player: PlayerId) =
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

proc addTransfer*(memory: OriginalMemory; transfer: Transfer; weekday: Weekday): bool =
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

proc forgetTransfers*(memory: OriginalMemory; month: int) =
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
