## The game in the memory of the running original: reading and changing it.

import std/options
import addresses, computer, processor
import io/[layouts, records, season_layouts]
import original_saves/[fact_reader, game_reader, history_reader, original_memory, world_reader]
import sim/[football_year, games, lists, random]
import sim/clubs/club_records
import sim/managers/job_market
import sim/matches/contests
import sim/players/[habits, new_players]
import sim/start/profiles
import sim/transfers/[deals, transfers]
from io/bytes import firstYear

export fact_reader, firstYear, game_reader, history_reader, original_memory, world_reader

# --- Live clubs ---
# Changes to the clubs of the running original and to those who lead them. `game_reader.nim` reads
# them.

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

# --- Live facts ---
# What there is only once in the game of the running original, besides what `fact_reader.nim`
# reads.

const
  slotAt = 0xA44977'u32

proc writePlayedLeagues*(memory: OriginalMemory; leagues: set[Country]) =
  for country, places in countries: memory.write(places.isPlayed.listed, uint8(country in leagues))

func readSlot*(memory: OriginalMemory): int = memory.readByte(slotAt)
  ## The number of the place where the game is saved.

proc writeDearestTransfer*(memory: OriginalMemory; dearest: FeeRecord) =
  ## Store the record of the world.
  var fields = dearest
  memory.openDearestTransfer(isWriting = true).exchange(fields)

# --- Live players ---
# Changes to the players of the running original, and quicker looks at them than those of
# `game_reader.nim`.

const
  nationAt = 0x8'u32 ## in a player
  regionAt = 0x1E'u32 ## in a club

func refreshBasics*(memory: OriginalMemory; id: PlayerId; player: var Player) =
  ## Only the most important of a player, for a look at all of them.
  memory.open(playerTable, int(id), isWriting = false).exchangeBasics(player)
  player.isMadeUp = int(id) >= memory.count(playerTable)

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

# --- Live game ---
# The game in the memory of the running original. `game_reader.nim` reads all of it; here, and in
# the modules for clubs, facts and players, are changes to it.

func countCompetitions*(memory: OriginalMemory): int = memory.count(competitionTable)

proc writeCompetition*(memory: OriginalMemory; id: CompetitionId; competition: Competition) =
  var fields = competition
  memory.open(competitionTable, int(id), isWriting = true).exchange(fields)

proc addTransfer*(memory: OriginalMemory; transfer: Transfer; weekday: Weekday) =
  ## Put a transfer behind the others. No test gets as far as there is room for.
  const mostTransfers = 4000
  let number = memory.count(transferTable)
  doAssert number < mostTransfers
  var (fields, day) = (transfer, ord(weekday) + 1)
  let record = memory.open(transferTable, number, isWriting = true)
  record.number 0, uint8, day
  record.exchange fields
  memory.write(transferTable.count.listed, int16(number + 1))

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

# --- Live names ---
# All names of the running original, as the rules for new people see them.

const
  (firstNameKind, familyNameKind) = (3'u8, 4'u8)

func toKind(number: uint8): NameKind =
  case number
  of firstNameKind: firstName
  of familyNameKind: familyName
  else: otherName

func readNames*(memory: OriginalMemory): seq[KnownName] =
  ## All names, in the order of their numbers.
  let count = int(memory.read(nameCount, uint32))
  let table = memory.view(nameRecords, count, NameRecord)
  let positions = memory.view(namePositions, count, uint32)
  result = newSeq[KnownName](count)
  for number, name in result.mpairs:
    let position = int(positions[number])
    if position >= count: raise newException(IndexDefect, "no name at " & $position)
    name.kind = table[position].kind.toKind
    name.people = int(cast[int16](table[position].count))
    if table[position].link >= 0: name.nation = some(ClubId(table[position].link))

# --- Live calendar ---
# The date and what goes with it, in the memory of the original.

func readDate(memory: OriginalMemory; places: array[3, Address]): Date =
  func part(number: int): int = int(memory.read(places[number], uint8))
  Date(day: part(0), month: part(1), year: firstYear + part(2))

func readYearDay*(memory: OriginalMemory): YearDay =
  ## What decides about a day, without who plays and what was planned for it.
  var game: Game
  memory.readFacts(game)
  result = YearDay(today: game.today.get, lastTurn: game.lastTurn.get(game.today.get),
                   lastSaved: memory.readDate(lastSavedAt), isCloseSeason: game.isCloseSeason)
  for country, league in game.leagues:
    if league.isPlayed: result.leagues.incl country

proc beginDay*(memory: OriginalMemory; date: Date) =
  ## It is the day after the last one now.
  for i, part in [date.day, date.month, date.year - firstYear]:
    memory.write(todayAt[i], uint8(part))
  memory.write(weekdayAt, memory.read(weekdayAt, uint8) mod 7 + 1)
  memory.write(daysPlayedAt, memory.read(daysPlayedAt, int16) + 1)

# --- Live random ---
# The random numbers of the running original. The rules of ChampyToo draw from them too, as long as
# both decide what happens in the game.

proc writeRandom*(memory: OriginalMemory; random: Random) = memory.write(stateAt, random.state)

# --- Live deals ---
# Changes to the deals about players of the running original, which `game_reader.nim` reads.

proc writeDeal*(memory: OriginalMemory; number: int; deal: Deal) =
  ## Store a deal that was changed, or one more.
  if number == memory.countDeals: memory.write(dealCount, int16(number + 1))
  var fields = deal
  memory.open(number, isWriting = true).exchange(fields)

proc writeDeals*(memory: OriginalMemory; deals: seq[Deal]) =
  ## Store all of them, and how many there are. What is behind the last one stays.
  memory.write(dealCount, int16(deals.len))
  for number, deal in deals: memory.writeDeal(number, deal)

# --- Live jobs ---
# The jobs of managers while the original runs: who applies, and what boards expect.

proc noteAnswer*(memory: OriginalMemory; person: HumanId; team: ClubId; answer: JobAnswer) =
  memory.write(person.placeOf(team, answer), 1'u8)

proc forgetAnswers*(memory: OriginalMemory; team: ClubId) =
  ## The job is taken.
  for id in memory.listHumans:
    for answer in JobAnswer: memory.write(id.placeOf(team, answer), 0'u8)

proc writeExpectedPlace*(memory: OriginalMemory; club: ClubId; division: CompetitionId;
                         place: int) =
  memory.write(club.placeOf.address + expectedPlacesAt + Address(division), int8(place))

# --- Live records ---
# The crowds of clubs in the memory of the running original.

func readCrowds*(memory: OriginalMemory; club: ClubId): Crowds =
  memory.openBook(club, isWriting = false).exchange(result)

proc writeCrowds*(memory: OriginalMemory; club: ClubId; crowds: Crowds) =
  var fields = crowds
  memory.openBook(club, isWriting = true).exchange(fields)

# --- Club records ---
# What the original notes of the best seasons of clubs.

const noteBestAt* = 0x2DE5C'u32

proc noteBest*(computer: Computer; id: ClubId) =
  ## See what a club has done better in this season than ever, and tell the person who leads it.
  computer.call(noteBestAt, {eax: int(id)})

# --- Match names ---
# The names of people as numbers in the original's list of all names. So it keeps them wherever it
# remembers somebody, such as in the reports of matches.

type NameNumbers = tuple[first, family: int32]

proc findNameNumbers*(computer: Computer; player: PlayerId): NameNumbers =
  ## The numbers of a player's names. Whoever keeps them has 16 bits for each.
  proc numberOf(text: Address; kind: uint8): int32 =
    int32(cast[int16](computer.call(numberOfNameAt, {eax: int(text), edx: int(kind)}) and 0xFFFF))
  let names = computer.memory.nameAddresses(player)
  (numberOf(names.first, firstNameKind), numberOf(names.family, familyNameKind))

# --- Led teams ---
# Which teams persons lead, in the memory of the original.

const managerAt = 0x25'u32 ## of a club

func isLedByPerson*(memory: OriginalMemory; team: ClubId; orOnHoliday = false): bool =
  ## Does somebody lead a team who is not on holiday, or who may be?
  let number = memory.read(team.placeOf.address + managerAt, int16)
  if number < 0: return false
  var (manager, person) = (Manager(), Human())
  memory.refresh(ManagerId(number), manager)
  if manager.human.isNone: return false
  memory.refresh(manager.human.get, person)
  orOnHoliday or not person.isOnHoliday

func listLedTeams*(memory: OriginalMemory; orOnHoliday = false): seq[ClubId] =
  ## The clubs and national teams that persons lead, without those of people on holiday, or with
  ## them.
  if memory.count(humanTable) == 0: return
  result = @[]
  for number in 0 ..< memory.count(clubTable):
    if memory.isLedByPerson(ClubId(number), orOnHoliday): result.add ClubId(number)
