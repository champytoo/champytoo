## The players of the game in progress, read out of the original's memory, and changes to them
## written back.

import ../io/layouts
import ../sim/[games, habits, profiles]
import guest_memory, layout, record_tables

const
  nationAt = 0x8'u32 ## in a player
  regionAt = 0x1E'u32 ## in a club
  mostPlayers* = 10_000 ## with those who are made up
  isUsedAt = 0x1EA0B8'u32.listed ## a byte for each of them

func placeOf*(id: PlayerId): tuple[address: Address, size: int] = playerTable.placeOf(int(id))
  ## The stretch of memory with a player's record.

func refresh*(memory: GuestMemory; id: PlayerId; player: var Player) =
  ## Read all of a player but his names, which take longest. The same for the others below.
  memory.open(playerTable, int(id), isWriting = false).exchange(player)
  player.isMadeUp = int(id) >= memory.count(playerTable)

func refreshBasics*(memory: GuestMemory; id: PlayerId; player: var Player) =
  ## Only the most important of a player, for a look at all of them.
  memory.open(playerTable, int(id), isWriting = false).exchangeBasics(player)
  player.isMadeUp = int(id) >= memory.count(playerTable)

func listNationals*(memory: GuestMemory; nation: ClubId): seq[PlayerId] =
  ## All players of a country.
  let first = playerTable.start.listed + nationAt
  result = @[]
  for number in 0 ..< memory.count(playerTable):
    if memory.read(first + Address(number * playerTable.size), int16) == int16(nation):
      result.add PlayerId(number)

func countPlayers*(memory: GuestMemory): int = memory.count(playerTable)
  ## How many there are without those who are made up for a while.

func readPlayer*(memory: GuestMemory; id: PlayerId): Player =
  ## One player, also one of those who are made up for a while and not in the list.
  memory.refresh(id, result)
  result.firstName = memory.text(playerTable, int(id), 0)
  result.secondName = memory.text(playerTable, int(id), 4)

func isUsed*(memory: GuestMemory; id: PlayerId): bool =
  ## Is it the number of somebody? It can be one who was made up for a team.
  memory.read(isUsedAt + Address(int(id)), uint8) != 0

proc markUsed*(memory: GuestMemory; id: PlayerId; isUsed: bool) =
  memory.write(isUsedAt + Address(int(id)), uint8(isUsed))

func nameAddresses*(memory: GuestMemory; id: PlayerId | ManagerId):
                    tuple[first, family: Address] =
  ## Where the texts of somebody's names are.
  let (start, _) = id.placeOf
  (memory.read(start, Address), memory.read(start + 4, Address))

func readProfile*(memory: GuestMemory; id: PlayerId): Profile =
  ## What other players are compared with. It is quick to read.
  let start = playerTable.start.listed + Address(int(id) * playerTable.size)
  let nation = memory.read(start + nationAt, int16)
  memory.open(playerTable, int(id), isWriting = false).exchange(result)
  if nation >= 0:
    result.region = memory.read(clubTable.start.listed + Address(int(nation) * clubTable.size) +
                                regionAt, int16)

func readHabits*(memory: GuestMemory; id: PlayerId): Habits =
  memory.open(playerTable, int(id), isWriting = false).exchange(result)

proc writePlayer*(memory: GuestMemory; id: PlayerId; player: Player) =
  ## Store a player who was changed. The names of a record cannot be, here and below.
  var fields = player
  memory.open(playerTable, int(id), isWriting = true).exchange(fields)

proc writeHabits*(memory: GuestMemory; id: PlayerId; habits: Habits) =
  var fields = habits
  memory.open(playerTable, int(id), isWriting = true).exchange(fields)

proc markPlayers*(memory: GuestMemory; marked: seq[PlayerId]) =
  ## Mark these players, and nobody else in the list.
  for number in 0 ..< int(memory.read(playerTable.count.listed, int16)):
    var player: Player
    memory.open(playerTable, number, isWriting = false).exchange(player)
    let isMarked = PlayerId(number) in marked
    if player.isMarked != isMarked:
      player.isMarked = isMarked
      memory.open(playerTable, number, isWriting = true).exchange(player)
