## The clubs in the original's memory and those who lead them, as `player_reader.nim` has the
## players.

import ../io/layouts
import ../sim/games
import addresses, original_memory, record_tables

const
  clubsByNameAt = 0x1E8EC0'u32
  hasMadeUpAt = 0xA0572C'u32.listed ## one byte for each club

func placeOf*(id: ClubId): tuple[address: Address, size: int] = clubTable.placeOf(int(id))

func placeOf*(id: ManagerId): tuple[address: Address, size: int] = managerTable.placeOf(int(id))

func placeOf*(id: HumanId): tuple[address: Address, size: int] = humanTable.placeOf(int(id))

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
