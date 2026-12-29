## The competitions in the original's memory: draws, tables, winners, and points in Europe.

import std/[algorithm, options]
import ../io/[layouts, records]
import ../sim/[games, lists]
import ../sim/competitions/[cup_draws, european_cups, rounds, tables]
import game_reader, original_memory

# --- Draw reader ---
# The draws of cups in the original's memory. Leagues have one too, for the order of their teams.

type DrawColumn* = enum
  ## What is kept of a pair in a draw, or of a team that waits to be drawn.
  homeTeams, homeOthers, awayTeams, awayOthers

const
  columns*: array[DrawColumn, uint32] = [0x20B'u32, 0x2FB, 0x3EB, 0x4DB]
  (seedCountAt*, enteredAt*, teamCountAt*) = (0x1CA'u32, 0x149'u32, 0x5D0'u32)
  (seedsAt*, seedGroupsAt*) = (0x14A'u32, 0x1CB'u32)
  losersAt* = [0x5CB'u32, 0x5CD] ## of the semi-finals
  arranged* = -2'i16

func countTeams*(memory: OriginalMemory; cup: CompetitionId): int =
  int(memory.read(cup.placeOf.address + teamCountAt, int8))

func cell*(cup: CompetitionId; column: DrawColumn; line: int): Address =
  cup.placeOf.address + columns[column] + uint32(2 * line)

func readTie(memory: OriginalMemory; cup: CompetitionId; line: int): Tie =
  func read(column: DrawColumn): Option[ClubId] =
    let number = memory.read(cup.cell(column, line), int16)
    if number >= 0: some(ClubId(number)) else: none(ClubId)
  Tie(home: Contender(team: read(homeTeams), other: read(homeOthers)),
      away: Contender(team: read(awayTeams), other: read(awayOthers)),
      isArranged: arranged in [memory.read(cup.cell(homeOthers, line), int16),
                               memory.read(cup.cell(awayOthers, line), int16)])

func readDraw*(memory: OriginalMemory; cup: CompetitionId): seq[Tie] =
  ## A line for each team that is in the draw.
  result = @[]
  for line in 0 ..< memory.countTeams(cup): result.add memory.readTie(cup, line)

func countEntered*(memory: OriginalMemory; cup: CompetitionId): int =
  int(memory.read(cup.placeOf.address + enteredAt, uint8))

func readSeeds(memory: OriginalMemory; cup: CompetitionId): seq[Seed] =
  let start = cup.placeOf.address
  result = @[]
  for i in 0 ..< int(memory.read(start + seedCountAt, int8)):
    result.add Seed(team: ClubId(memory.read(start + seedsAt + uint32(2 * i), int16)),
                    group: int(memory.read(start + seedGroupsAt + uint32(i), int8)))

func readKnownSeeds*(memory: OriginalMemory; cup: CompetitionId): seq[Seed] =
  ## None if the first two are the same team: then nobody has chosen them yet.
  result = memory.readSeeds(cup)
  if result.len > 1 and result[0].team == result[1].team: result.setLen(0)

func readLosers*(memory: OriginalMemory; cup: CompetitionId): array[2, ClubId] =
  result = default(array[2, ClubId])
  for i, offset in losersAt:
    result[i] = ClubId(memory.read(cup.placeOf.address + offset, int16))

# --- Winner reader ---
# What a competition has for its winners, and who they were in the last years.

const
  photoAt = 0x10'u32 ## the name of a file
  (perPointAt, forWinnerAt) = (0x28'u32, 0x38'u32)
  finalsAt* = 0x5D4'u32
  mostFinals* = 20
  finalSize = 8
  (hostAt*, winnerAt*, runnerUpAt*, isSharedAt*) = (1'u32, 3'u32, 5'u32, 7'u32)
  firstYear = 1900

type Rewards = object
  ## What a competition has for those who do well.
  photo*: string ## to show with the winner; empty if any will do
  perPoint*, forWinner*: float

func readRewards*(memory: OriginalMemory; id: CompetitionId): Rewards =
  let start = id.placeOf.address
  Rewards(photo: memory.readText(start + photoAt),
          perPoint: memory.read(start + perPointAt, float64),
          forWinner: memory.read(start + forWinnerAt, float64))

func readFinal(memory: OriginalMemory; start: Address): PastFinal =
  func readTeam(offset: uint32; first = 0): Option[ClubId] =
    let number = memory.read(start + offset, int16)
    if number >= first: some(ClubId(number)) else: none(ClubId)
  # The first club is no real one: it stands for the host where there was no final.
  PastFinal(year: firstYear + int(memory.read(start, uint8)), host: readTeam(hostAt, first = 1),
            winner: readTeam(winnerAt), runnerUp: readTeam(runnerUpAt),
            isShared: memory.read(start + isSharedAt, uint8) != 0)

func readFinals*(memory: OriginalMemory; id: CompetitionId): seq[PastFinal] =
  ## The latest one first. A year of 0 ends the list.
  result = @[]
  for i in 0 ..< mostFinals:
    let start = id.placeOf.address + finalsAt + uint32(i * finalSize)
    if memory.read(start, uint8) == 0: return
    result.add memory.readFinal(start)

# --- League table reader ---
# The tables of competitions and who takes part in them, in the original's memory.

const
  tablesAt* = 0x152698'u32.listed
  tableSize* = 0x67B
  lineSize* = 0x42
  linesAt = 8
  tableTeamCountAt = 2'u32
  competitionsAt* = 0x172D08'u32.listed
  competitionSize* = 0x7D4
  (firstTableAt*, pointsPerWinAt) = (0x51'u32, 0x52'u32)
  (entrantsAt*, entrantCountAt*) = (0x58'u32, 0x148'u32)

func startOf*(id: CompetitionId): Address =
  competitionsAt + uint32(int(id) * competitionSize)

func readEntrants*(memory: OriginalMemory; competition: CompetitionId): seq[ClubId] =
  ## The teams that take part in a competition.
  let start = competition.startOf
  result = @[]
  for i in 0 ..< int(memory.read(start + entrantCountAt, int8)):
    result.add ClubId(memory.read(start + entrantsAt + uint32(2 * i), int16))

func open*(memory: OriginalMemory; table: int; isWriting: bool): Record =
  openRecord(memory.place(tablesAt + uint32(table * tableSize), tableSize), tableSize, isWriting)

func openLine*(memory: OriginalMemory; table, line: int; isWriting: bool): Record =
  let start = tablesAt + uint32(table * tableSize + linesAt + line * lineSize)
  openRecord(memory.place(start, lineSize), lineSize, isWriting)

func findTable*(memory: OriginalMemory; competition: CompetitionId; group: int): int =
  ## Where a table of a competition is among all.
  int(memory.read(competition.startOf + firstTableAt, int8)) + group

func readTable*(memory: OriginalMemory; competition: CompetitionId; group = 0): LeagueTable =
  ## A table of a competition. Those with groups have more than one.
  let number = memory.findTable(competition, group)
  memory.open(number, isWriting = false).exchange(result)
  let start = tablesAt + uint32(number * tableSize)
  result.lines.setLen(int(memory.read(start + tableTeamCountAt, int8)))
  for i, line in result.lines.mpairs:
    memory.openLine(number, i, isWriting = false).exchange(line)
  result.pointsPerWin = int(memory.read(competition.startOf + pointsPerWinAt, int8))

# --- European points reader ---
# What clubs and countries have done in Europe, in the memory of the original.

const
  pointsAt* = 0x75'u32 ## of a club, a byte for each season
  matchesAt = 0x7B'u32 ## the same
  olderRatingsAt = 0x85'u32 ## from the second one on, which places in the UEFA Cup are for
  yearsForPlaces = 5
  (placesAt, rankAt) = (0xA4'u32, 0xA5'u32)

func readCountries(memory: OriginalMemory; game: Game): seq[EuropeanCountry] =
  ## The countries of Europe, in the order of the original's list.
  result = @[]
  for id, club in game.clubs:
    if club.continent != some(europe): continue
    let start = id.placeOf.address
    var country = EuropeanCountry(country: id, places: int(memory.read(start + placesAt, int8)),
                                  rank: int(memory.read(start + rankAt, int8)))
    for year in 0 ..< yearsForPlaces:
      country.points += int(memory.read(start + olderRatingsAt + uint32(4 * year), int32))
    result.add country

func readRanking*(memory: OriginalMemory; game: Game): seq[EuropeanCountry] =
  ## Those with places in the UEFA Cup, the best first.
  for country in memory.readCountries(game):
    if country.places > 0: result.add country
  result.sort(proc (one, other: EuropeanCountry): int = cmp(one.rank, other.rank))

func readSeasons*(memory: OriginalMemory; club: ClubId): History[EuropeanSeason] =
  let start = club.placeOf.address
  result = default(History[EuropeanSeason])
  for year, season in result.mpairs:
    season.points = int(memory.read(start + pointsAt + uint32(year), int8))
    season.matches = int(memory.read(start + matchesAt + uint32(year), int8))

# --- Host grounds ---
# The grounds of a great competition of countries, in the original's memory.

const listAt* = 0x97F690'u32.listed

func readHostGrounds*(memory: OriginalMemory): seq[ClubId] =
  ## All ten places, where a smaller tournament uses only the first.
  const mostGrounds = 10
  result = @[]
  for i in 0 ..< mostGrounds: result.add ClubId(memory.read(listAt + uint32(2 * i), int16))
