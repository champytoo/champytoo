## Changes to the clubs of the running original and to those who lead them, as `live_players.nim`
## has the players. `club_reader.nim` reads them.

import io/layouts
import original_saves/[addresses, club_reader, original_memory, record_tables]
import sim/games
import sim/players/new_names
export club_reader

func countManagers*(memory: OriginalMemory): int = memory.count(managerTable)

proc writeClub*(memory: OriginalMemory; id: ClubId; club: Club) =
  var fields = club
  memory.open(clubTable, int(id), isWriting = true).exchange(fields)

proc writeManager*(memory: OriginalMemory; id: ManagerId; manager: Manager) =
  var fields = manager
  memory.open(managerTable, int(id), isWriting = true).exchange(fields)

proc writeHuman*(memory: OriginalMemory; id: HumanId; human: Human) =
  var fields = human
  memory.open(humanTable, int(id), isWriting = true).exchange(fields)

func readHomes*(memory: OriginalMemory): seq[Home] =
  ## What part of the world each club and country belongs to.
  result = @[]
  for number in 0 ..< memory.count(clubTable):
    let start = clubTable.start.listed + Address(number * clubTable.size)
    result.add Home(continent: memory.read(start + 0x1C, int16),
                    region: memory.read(start + 0x1E, int16))
