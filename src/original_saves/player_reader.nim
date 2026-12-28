## The players in the original's memory.

import ../io/layouts
import ../sim/games
import ../sim/players/habits
import addresses, original_memory, record_tables

const
  mostPlayers* = 10_000 ## with those who are made up
  isUsedAt* = 0x1EA0B8'u32.listed ## a byte for each of them

func placeOf*(id: PlayerId): tuple[address: Address, size: int] = playerTable.placeOf(int(id))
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
