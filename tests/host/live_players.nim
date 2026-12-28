## Changes to the players of the running original, and quicker looks at them than those of
## `player_reader.nim`.

import io/layouts
import original_saves/[addresses, original_memory, player_reader, record_tables]
import sim/[games, habits, profiles]
export player_reader

const
  nationAt = 0x8'u32 ## in a player
  regionAt = 0x1E'u32 ## in a club

func refreshBasics*(memory: OriginalMemory; id: PlayerId; player: var Player) =
  ## Only the most important of a player, for a look at all of them.
  memory.open(playerTable, int(id), isWriting = false).exchangeBasics(player)
  player.isMadeUp = int(id) >= memory.count(playerTable)

func listNationals*(memory: OriginalMemory; nation: ClubId): seq[PlayerId] =
  ## All players of a country.
  let first = playerTable.start.listed + nationAt
  result = @[]
  for number in 0 ..< memory.count(playerTable):
    if memory.read(first + Address(number * playerTable.size), int16) == int16(nation):
      result.add PlayerId(number)

func countPlayers*(memory: OriginalMemory): int = memory.count(playerTable)
  ## How many there are without those who are made up for a while.

proc markUsed*(memory: OriginalMemory; id: PlayerId; isUsed: bool) =
  memory.write(isUsedAt + Address(int(id)), uint8(isUsed))

func readProfile*(memory: OriginalMemory; id: PlayerId): Profile =
  ## What other players are compared with. It is quick to read.
  let start = playerTable.start.listed + Address(int(id) * playerTable.size)
  let nation = memory.read(start + nationAt, int16)
  memory.open(playerTable, int(id), isWriting = false).exchange(result)
  if nation >= 0:
    result.region = memory.read(clubTable.start.listed + Address(int(nation) * clubTable.size) +
                                regionAt, int16)

proc writePlayer*(memory: OriginalMemory; id: PlayerId; player: Player) =
  ## Store a player who was changed. The names of a record cannot be, here and below.
  var fields = player
  memory.open(playerTable, int(id), isWriting = true).exchange(fields)

proc writeHabits*(memory: OriginalMemory; id: PlayerId; habits: Habits) =
  var fields = habits
  memory.open(playerTable, int(id), isWriting = true).exchange(fields)

proc markPlayers*(memory: OriginalMemory; marked: seq[PlayerId]) =
  ## Mark these players, and nobody else in the list.
  for number in 0 ..< int(memory.read(playerTable.count.listed, int16)):
    var player: Player
    memory.open(playerTable, number, isWriting = false).exchange(player)
    let isMarked = PlayerId(number) in marked
    if player.isMarked != isMarked:
      player.isMarked = isMarked
      memory.open(playerTable, number, isWriting = true).exchange(player)
