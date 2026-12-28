## The clubs of the game in progress and those who lead them, as `live_players.nim` has the players.

import std/options
import ../io/layouts
import ../sim/[games, new_names]
import guest_memory, layout, record_tables

const
  clubsByNameAt = 0x1E8EC0'u32
  unknownOfManagers = 0x1C'u32 ## where in their records
  hasMadeUpAt = 0xA0572C'u32.listed ## one byte for each club

func placeOf*(id: ClubId): tuple[address: Address, size: int] = clubTable.placeOf(int(id))

func placeOf*(id: ManagerId): tuple[address: Address, size: int] = managerTable.placeOf(int(id))

func placeOf*(id: HumanId): tuple[address: Address, size: int] = humanTable.placeOf(int(id))

func countClubs*(memory: GuestMemory): int = memory.count(clubTable)

func listClubsWithMadeUp*(memory: GuestMemory): seq[ClubId] =
  ## The clubs that players were made up for.
  let clubCount = memory.countClubs
  let marks = memory.view(hasMadeUpAt, clubCount, bool)
  result = @[]
  for number in 0 ..< clubCount:
    if marks[number]: result.add ClubId(number)

func countManagers*(memory: GuestMemory): int = memory.count(managerTable)

func listHumans*(memory: GuestMemory): seq[HumanId] =
  ## All the people who play.
  result = @[]
  for number in 0 ..< memory.count(humanTable): result.add HumanId(number)

func refresh*(memory: GuestMemory; id: ClubId; club: var Club) =
  memory.open(clubTable, int(id), isWriting = false).exchange(club)

func refresh*(memory: GuestMemory; id: ManagerId; manager: var Manager) =
  memory.open(managerTable, int(id), isWriting = false).exchange(manager)

func refresh*(memory: GuestMemory; id: HumanId; human: var Human) =
  memory.open(humanTable, int(id), isWriting = false).exchange(human)

func refreshGround*(memory: GuestMemory; id: ClubId; club: var Club) =
  ## Read where a club plays, which `refresh` leaves out like all names.
  club.town = memory.text(clubTable, int(id), 20)
  club.ground = memory.text(clubTable, int(id), 24)

func readClub*(memory: GuestMemory; id: ClubId): Club =
  memory.refresh(id, result)
  result.shortName = memory.text(clubTable, int(id), 0)
  result.longName = memory.text(clubTable, int(id), 4)
  result.englishShortName = memory.text(clubTable, int(id), 8)
  result.englishLongName = memory.text(clubTable, int(id), 12)
  result.nationality = memory.text(clubTable, int(id), 16)
  memory.refreshGround(id, result)

func readManager*(memory: GuestMemory; id: ManagerId): Manager =
  memory.refresh(id, result)
  result.firstName = memory.text(managerTable, int(id), 0)
  result.secondName = memory.text(managerTable, int(id), 4)

func readHuman*(memory: GuestMemory; id: HumanId): Human =
  memory.refresh(id, result)

proc writeClub*(memory: GuestMemory; id: ClubId; club: Club) =
  var fields = club
  memory.open(clubTable, int(id), isWriting = true).exchange(fields)

proc writeManager*(memory: GuestMemory; id: ManagerId; manager: Manager) =
  var fields = manager
  memory.open(managerTable, int(id), isWriting = true).exchange(fields)

proc writeHuman*(memory: GuestMemory; id: HumanId; human: Human) =
  var fields = human
  memory.open(humanTable, int(id), isWriting = true).exchange(fields)

proc storeNewManager*(memory: GuestMemory; id: ManagerId; manager: Manager;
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

proc countNewManager*(memory: GuestMemory) =
  ## The last person who was stored counts from now on.
  memory.write(managerTable.count.listed, int16(memory.count(managerTable) + 1))
  memory.write(humanTable.count.listed, uint8(memory.count(humanTable) + 1))

proc removeHuman*(memory: GuestMemory; id: HumanId) =
  ## Put all that is known of the last person in the place of this one, and forget the last.
  let last = memory.count(humanTable) - 1
  func place(number: int): Address = humanTable.start.listed + Address(number * humanTable.size)
  memory.writeBytes(place(int(id)), memory.readBytes(place(last), humanTable.size))
  memory.write(humanTable.count.listed, uint8(last))

func readHomes*(memory: GuestMemory): seq[Home] =
  ## What part of the world each club and country belongs to.
  result = @[]
  for number in 0 ..< memory.count(clubTable):
    let start = clubTable.start.listed + Address(number * clubTable.size)
    result.add Home(continent: memory.read(start + 0x1C, int16),
                    region: memory.read(start + 0x1E, int16))

func readClubsByName*(memory: GuestMemory): seq[ClubId] =
  ## All clubs in the order of their names.
  result = @[]
  for i in 0 ..< memory.count(clubTable):
    result.add ClubId(memory.read(clubsByNameAt.listed + Address(2 * i), int16))
