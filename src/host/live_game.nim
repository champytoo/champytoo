## The game in progress, read out of the original's memory as `sim/` knows it, and changes to it
## written back.

import ../io/[competition_layouts, layouts, records, texts]
import ../sim/[games, habits, new_names, profiles, transfers]
import guest_memory, layout, live_competitions

type
  RecordTable* = object
    ## Where the original keeps all records of a kind.
    start*: Address
    size*: int ## of a record
    count: Address ## where the number of records is
  CountryPlaces = object
    ## Where the numbers are that belong to a country.
    isPlayed: Address
    nations, divisions: seq[Address]
    lowerDivision: Address

const
  clubTable* = RecordTable(start: 0x585260, size: 0x5BA, count: 0xA3AF6A)
  managerTable* = RecordTable(start: 0x1EFDB0, size: 0x27, count: 0xA3AF30)
  humanTable* = RecordTable(start: 0x18BBC8, size: 0x11FB, count: 0xA4495A)
  playerTable* = RecordTable(start: 0x1F3DE0, size: 0x168, count: 0xA3AF32)
  competitionTable* = RecordTable(start: 0x172D08, size: 0x7D4, count: 0xA3AF2C)
  transferTable* = RecordTable(start: 0xF9850, size: 0x15, count: 0xA3AF26)
  clubsByNameAt = 0x1E8EC0'u32
  waysOutAt = [0xA3AF48'u32, 0xA3AF5C]
  (retiredAt, nonLeagueAt, freeTransferAt, schoolboyAt) =
    (0xA3AF38'u32, 0xA3AF42'u32, 0xA3AF48'u32, 0xA3AF5C'u32)
  standInsAt = [0xA3AF38'u32, 0xA3AF40, 0xA3AF42, 0xA3AF48, 0xA3AF5C]
  minorTeamAt = 0xA3AF40'u32
  greatRivalsAt = [@[0xA3AF4A'u32, 0xA3AF5E, 0xA3AF3C], @[0xA3AF56'u32, 0xA3AF4C],
                   @[0xA3AF3E'u32, 0xA3AF46]]
  priceLevelAt = 0x8BC5C8'u32
  dearestTransferAt = 0xA433A8'u32.listed
  feeRecordSize = 0x19
  withoutLateRoundsAt = [0xA44947'u32, 0xA4494B]
  unattachedAt = [0xA3AF40'u32, 0xA3AF42]
  usualRatingAt = 0xA3AF78'u32
  offeredClubAt = 0xA3AF76'u32
  daysPlayedAt = 0xA3AF7A'u32
  weekdayAt = 0xA44970'u32 ## 1 is Sunday
  todayAt = [0xA4496C'u32, 0xA4496E, 0xA4496F] ## day, month and year
  lastTurnAt = [0xA4496B'u32, 0xA44969, 0xA4496D]
  seasonAt = 0xA44975'u32
  firstSeasonAt = 0xA44976'u32
  seasonsBegunAt = 0xA44978'u32
  closeSeasonAt = 0xA44971'u32
  settingUpAt = 0xA44965'u32
  foreignerRuleAt = 0xA4496A'u32
  slotAt = 0xA44977'u32
  unknownOfManagers = 0x1C'u32 ## where in their records
  firstYear = 1900
  nationAt = 0x8'u32 ## in a player
  regionAt = 0x1E'u32 ## in a club
  friendliesAt = [0xA44944'u32, 0xA4494D]
  homeFriendliesAt: array[Country, Address] = [0xA44934'u32, 0xA44933, 0xA44936, 0xA4491B,
    0xA4491F, 0xA44924, 0xA4491D, 0xA44906, 0xA44904]
  specialNationsAt: array[SpecialNation, Address] = [0xA3AF70'u32, 0xA3AF74, 0xA3AF58, 0xA3AF44,
    0xA3AF52, 0xA3AF54, 0xA3AF5A]
  countries: array[Country, CountryPlaces] = [
    CountryPlaces(isPlayed: 0xA448FB, nations: @[0xA3AF70'u32, 0xA3AF64, 0xA3AF6E, 0xA3AF66],
                  divisions: @[0xA44943'u32, 0xA4492B, 0xA4492C, 0xA4492D],
                  lowerDivision: 0xA4493A),
    CountryPlaces(isPlayed: 0xA448FC, nations: @[0xA3AF74'u32],
                  divisions: @[0xA4493C'u32, 0xA4493E, 0xA44942, 0xA44940],
                  lowerDivision: 0xA44938),
    CountryPlaces(isPlayed: 0xA448FE, nations: @[0xA3AF6C'u32],
                  divisions: @[0xA44931'u32, 0xA44932],
                  lowerDivision: 0xA4493D),
    CountryPlaces(isPlayed: 0xA448FF, nations: @[0xA3AF68'u32],
                  divisions: @[0xA4492E'u32, 0xA4492F],
                  lowerDivision: 0xA44928),
    CountryPlaces(isPlayed: 0xA448FD, nations: @[0xA3AF4E'u32],
                  divisions: @[0xA44917'u32, 0xA44918],
                  lowerDivision: 0xA44919),
    CountryPlaces(isPlayed: 0xA44900, nations: @[0xA3AF72'u32],
                  divisions: @[0xA44920'u32, 0xA44922],
                  lowerDivision: 0xA44927),
    CountryPlaces(isPlayed: 0xA44901, nations: @[0xA3AF62'u32],
                  divisions: @[0xA44913'u32, 0xA44914],
                  lowerDivision: 0xA44929),
    CountryPlaces(isPlayed: 0xA44902, nations: @[0xA3AF60'u32],
                  divisions: @[0xA4490E'u32, 0xA4490F],
                  lowerDivision: 0xA44908),
    CountryPlaces(isPlayed: 0xA44903, nations: @[0xA3AF58'u32],
                  divisions: @[0xA4490A'u32, 0xA4490C],
                  lowerDivision: 0xA44907)]

func placeOf(table: RecordTable; number: int): tuple[address: Address, size: int] =
  (table.start.listed + Address(number * table.size), table.size)

func placeOf*(id: PlayerId): tuple[address: Address, size: int] = playerTable.placeOf(int(id))
  ## The stretch of memory with a player's record.

func placeOf*(id: ClubId): tuple[address: Address, size: int] = clubTable.placeOf(int(id))

func placeOf*(id: ManagerId): tuple[address: Address, size: int] = managerTable.placeOf(int(id))

func placeOf*(id: CompetitionId): tuple[address: Address, size: int] =
  competitionTable.placeOf(int(id))

func open*(memory: GuestMemory; table: RecordTable; number: int; isWriting: bool): Record =
  ## A record of a table.
  let (start, size) = table.placeOf(number)
  openRecord(memory.place(start, size), size, isWriting)

func text(memory: GuestMemory; table: RecordTable; number: int; offset: Address): string =
  ## The text whose address is in a record.
  let start = table.start.listed + Address(number * table.size)
  memory.readText(memory.read(start + offset, Address)).decode

func count*(memory: GuestMemory; table: RecordTable): int =
  ## How many records a table has.
  if table == humanTable: int(memory.read(table.count.listed, uint8))
  else: int(memory.read(table.count.listed, int16))

func refresh*(memory: GuestMemory; id: PlayerId; player: var Player) =
  ## Read all of a player but his names, which take longest. The same for the others below.
  memory.open(playerTable, int(id), isWriting = false).exchange(player)
  player.isMadeUp = int(id) >= memory.count(playerTable)

func refreshBasics*(memory: GuestMemory; id: PlayerId; player: var Player) =
  ## Only the most important of a player, for a look at all of them.
  memory.open(playerTable, int(id), isWriting = false).exchangeBasics(player)
  player.isMadeUp = int(id) >= memory.count(playerTable)

func countPlayers*(memory: GuestMemory): int = memory.count(playerTable)
  ## How many there are without those who are made up for a while.

func countClubs*(memory: GuestMemory): int = memory.count(clubTable)

func countCompetitions*(memory: GuestMemory): int = memory.count(competitionTable)

func refresh*(memory: GuestMemory; id: ClubId; club: var Club) =
  memory.open(clubTable, int(id), isWriting = false).exchange(club)

func refresh*(memory: GuestMemory; id: ManagerId; manager: var Manager) =
  memory.open(managerTable, int(id), isWriting = false).exchange(manager)

func refresh*(memory: GuestMemory; id: HumanId; human: var Human) =
  memory.open(humanTable, int(id), isWriting = false).exchange(human)

func refresh*(memory: GuestMemory; id: CompetitionId; competition: var Competition) =
  memory.open(competitionTable, int(id), isWriting = false).exchange(competition)

func readPlayer*(memory: GuestMemory; id: PlayerId): Player =
  ## One player, also one of those who are made up for a while and not in the list.
  memory.refresh(id, result)
  result.firstName = memory.text(playerTable, int(id), 0)
  result.secondName = memory.text(playerTable, int(id), 4)

func nameAddresses*(memory: GuestMemory; id: PlayerId | ManagerId):
                    tuple[first, family: Address] =
  ## Where the texts of somebody's names are.
  let (start, _) = id.placeOf
  (memory.read(start, Address), memory.read(start + 4, Address))

func refreshGround*(memory: GuestMemory; id: ClubId; club: var Club) =
  ## Read where a club plays, which `refresh` leaves out like all names.
  club.town = memory.text(clubTable, int(id), 20)
  club.ground = memory.text(clubTable, int(id), 24)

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

func readCompetition*(memory: GuestMemory; id: CompetitionId): Competition =
  memory.refresh(id, result)
  result.code = memory.text(competitionTable, int(id), 0)
  result.shortName = memory.text(competitionTable, int(id), 8)
  result.name = memory.text(competitionTable, int(id), 12)

proc writePlayer*(memory: GuestMemory; id: PlayerId; player: Player) =
  ## Store a player who was changed. The names of a record cannot be, here and below.
  var fields = player
  memory.open(playerTable, int(id), isWriting = true).exchange(fields)

proc writeHabits*(memory: GuestMemory; id: PlayerId; habits: Habits) =
  var fields = habits
  memory.open(playerTable, int(id), isWriting = true).exchange(fields)

proc writeClub*(memory: GuestMemory; id: ClubId; club: Club) =
  var fields = club
  memory.open(clubTable, int(id), isWriting = true).exchange(fields)

proc writeCompetition*(memory: GuestMemory; id: CompetitionId; competition: Competition) =
  var fields = competition
  memory.open(competitionTable, int(id), isWriting = true).exchange(fields)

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
  memory.writeHuman(person, human)

proc countNewManager*(memory: GuestMemory) =
  ## The last person who was stored counts from now on.
  memory.write(managerTable.count.listed, int16(memory.count(managerTable) + 1))
  memory.write(humanTable.count.listed, uint8(memory.count(humanTable) + 1))

proc writePlayedLeagues*(memory: GuestMemory; leagues: set[Country]) =
  for country, places in countries: memory.write(places.isPlayed.listed, uint8(country in leagues))

func readPlayedLeagues*(memory: GuestMemory): set[Country] =
  for country, places in countries:
    if memory.read(places.isPlayed.listed, uint8) != 0: result.incl country

proc removeHuman*(memory: GuestMemory; id: HumanId) =
  ## Put all that is known of the last person in the place of this one, and forget the last.
  let last = memory.count(humanTable) - 1
  func place(number: int): Address = humanTable.start.listed + Address(number * humanTable.size)
  memory.writeBytes(place(int(id)), memory.readBytes(place(last), humanTable.size))
  memory.write(humanTable.count.listed, uint8(last))

proc markPlayers*(memory: GuestMemory; marked: seq[PlayerId]) =
  ## Mark these players, and nobody else in the list.
  for number in 0 ..< int(memory.read(playerTable.count.listed, int16)):
    var player: Player
    memory.open(playerTable, number, isWriting = false).exchange(player)
    let isMarked = PlayerId(number) in marked
    if player.isMarked != isMarked:
      player.isMarked = isMarked
      memory.open(playerTable, number, isWriting = true).exchange(player)

func readHomes*(memory: GuestMemory): seq[Home] =
  ## What part of the world each club and country belongs to.
  for number in 0 ..< memory.count(clubTable):
    let start = clubTable.start.listed + Address(number * clubTable.size)
    result.add Home(continent: memory.read(start + 0x1C, int16),
                    region: memory.read(start + 0x1E, int16))

func readByte(memory: GuestMemory; listing: Address): int =
  int(memory.read(listing.listed, uint8))

func readSlot*(memory: GuestMemory): int = memory.readByte(slotAt)
  ## The number of the place where the game is saved.

func readClubId(memory: GuestMemory; listing: Address): Option[ClubId] =
  let number = memory.read(listing.listed, int16)
  if number < 0: none(ClubId) else: some(ClubId(number))

func readClubIds(memory: GuestMemory; places: openArray[Address]): seq[ClubId] =
  ## The clubs whose numbers are at these places.
  for place in places:
    let club = memory.readClubId(place)
    if club.isSome: result.add club.get

func readDate(memory: GuestMemory; places: array[3, Address]): Option[Date] =
  let day = memory.readByte(places[0])
  if day == 0: return none(Date)
  some(Date(day: day, month: memory.readByte(places[1]),
            year: firstYear + memory.readByte(places[2])))

func readList[Id, T](memory: GuestMemory; table: RecordTable;
                     readItem: proc (memory: GuestMemory; id: Id): T {.nimcall, noSideEffect.}):
                     List[Id, T] =
  let count = memory.count(table)
  result.items = newSeqOfCap[T](count)
  for number in 0 ..< count: result.add readItem(memory, Id(number))

func readLeagues(memory: GuestMemory): array[Country, League] =
  for country, league in result.mpairs:
    league.isPlayed = memory.readByte(countries[country].isPlayed) != 0
    league.nations = memory.readClubIds(countries[country].nations)
    for place in countries[country].divisions:
      league.divisions.add CompetitionId(memory.readByte(place))
    league.lowerDivision = CompetitionId(memory.readByte(countries[country].lowerDivision))
    league.friendlies = CompetitionId(memory.readByte(homeFriendliesAt[country]))

func readFriendlies(memory: GuestMemory; leagues: array[Country, League]): seq[CompetitionId] =
  for place in friendliesAt: result.add CompetitionId(memory.readByte(place))
  for league in leagues:
    if league.isPlayed: result.add league.friendlies

func openDearestTransfer(memory: GuestMemory; isWriting: bool): Record =
  openRecord(memory.place(dearestTransferAt, feeRecordSize), feeRecordSize, isWriting)

proc writeDearestTransfer*(memory: GuestMemory; dearest: FeeRecord) =
  ## Store the record of the world.
  var fields = dearest
  memory.openDearestTransfer(isWriting = true).exchange(fields)

func readToday*(memory: GuestMemory): Option[Date] = memory.readDate(todayAt)

func readFacts*(memory: GuestMemory; game: var Game) =
  ## All that is not in one of the lists.
  game.standIns = memory.readClubIds(standInsAt)
  game.unattached = memory.readClubIds(unattachedAt)
  game.waysOut = memory.readClubIds(waysOutAt)
  game.minorTeam = memory.readClubId(minorTeamAt)
  for i, places in greatRivalsAt: game.greatRivals[i] = memory.readClubIds(places)
  game.priceLevel = memory.read(priceLevelAt.listed, float64)
  game.withoutLateRounds.setLen(0)
  for place in withoutLateRoundsAt:
    game.withoutLateRounds.add CompetitionId(memory.readByte(place))
  memory.openDearestTransfer(isWriting = false).exchange(game.dearestTransfer)
  game.nonLeague = memory.readClubId(nonLeagueAt)
  game.freeTransfer = memory.readClubId(freeTransferAt)
  game.schoolboy = memory.readClubId(schoolboyAt)
  game.retired = memory.readClubId(retiredAt)
  game.leagues = memory.readLeagues
  for nation, place in specialNationsAt: game.specialNations[nation] = memory.readClubId(place)
  game.friendlies = memory.readFriendlies(game.leagues)
  game.famous = memory.readFamous
  game.usualRating = memory.read(usualRatingAt.listed, int16)
  game.offeredClub = memory.readClubId(offeredClubAt)
  game.daysPlayed = int(memory.read(daysPlayedAt.listed, int16))
  game.today = memory.readToday
  game.weekday = Weekday(max(0, memory.readByte(weekdayAt) - 1))
  game.lastTurn = memory.readDate(lastTurnAt)
  game.season = firstYear + memory.readByte(seasonAt)
  game.firstSeason = firstYear + memory.readByte(firstSeasonAt)
  game.seasonsBegun = memory.readByte(seasonsBegunAt)
  game.isCloseSeason = memory.readByte(closeSeasonAt) != 0
  game.isBeingSetUp = memory.readByte(settingUpAt) != 0
  game.hasForeignerRule = memory.readByte(foreignerRuleAt) != 0

func readClubsByName*(memory: GuestMemory): seq[ClubId] =
  ## All clubs in the order of their names.
  for i in 0 ..< memory.count(clubTable):
    result.add ClubId(memory.read(clubsByNameAt.listed + Address(2 * i), int16))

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
