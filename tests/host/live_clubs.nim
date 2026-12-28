## Changes to the clubs of the running original and to those who lead them, as `live_players.nim`
## has the players. `club_reader.nim` reads them.

import std/options
import io/layouts
import original_saves/[addresses, club_reader, original_memory, record_tables]
import sim/[games, new_names]
export club_reader

const
  unknownOfManagers = 0x1C'u32 ## where in their records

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

proc storeNewManager*(memory: OriginalMemory; id: ManagerId; manager: Manager;
                      names: array[2, Address]) =
  ## Keep a new person and who they are as a manager, whose names are at these places. They do not
  ## count yet.
  let start = managerTable.start.listed + Address(int(id) * managerTable.size)
  for i, name in names: memory.write(start + Address(4 * i), name)
  memory.write(start + unknownOfManagers, 0'u8)
  memory.writeManager(id, manager)
  let person = manager.human.get
  var human: Human
  memory.refresh(person, human)
  human.manager = id
  human.isOnHoliday = false # whoever had the number before may have been
  memory.writeHuman(person, human)

proc countNewManager*(memory: OriginalMemory) =
  ## The last person who was stored counts from now on.
  memory.write(managerTable.count.listed, int16(memory.count(managerTable) + 1))
  memory.write(humanTable.count.listed, uint8(memory.count(humanTable) + 1))

proc removeHuman*(memory: OriginalMemory; id: HumanId) =
  ## Put all that is known of the last person in the place of this one, and forget the last.
  let last = memory.count(humanTable) - 1
  func place(number: int): Address = humanTable.start.listed + Address(number * humanTable.size)
  memory.writeBytes(place(int(id)), memory.readBytes(place(last), humanTable.size))
  memory.write(humanTable.count.listed, uint8(last))

func readHomes*(memory: OriginalMemory): seq[Home] =
  ## What part of the world each club and country belongs to.
  result = @[]
  for number in 0 ..< memory.count(clubTable):
    let start = clubTable.start.listed + Address(number * clubTable.size)
    result.add Home(continent: memory.read(start + 0x1C, int16),
                    region: memory.read(start + 0x1E, int16))
