## The search for matches in the place of the original's, and what a team has ahead.

import std/options
import computer, live_competitions, partial_game, processor
import original_saves/[competition_reader, fixture_reader, original_memory]
import sim/[calendar, football_year, games]
import sim/competitions/[fixtures, standings]
from io/bytes import firstYear

# --- Fixtures bridge ---
# The search for a match by its date, in the place of the original's.

const
  findNextFixtureAt* = 0x40FDC'u32
  findOnDayAt* = 0x40CC4'u32
  countOnDayAt* = 0x40C84'u32
  readFirstLegAt* = 0x410C8'u32
  anything = -1
  forwardStep = 1
  argumentCount = 7
  nothing = -1

type
  Request = object
    ## What the original asks for. A date is in three bytes: `eax`, `edx` and `ebx` have the
    ## addresses of the day, the month and the year.
    dateAt: array[3, Address]
    search: FixtureSearch
    direction: SearchDirection
    wantsDays: bool ## how many until then, up to `mostDaysAhead`, and not which match

func toChoice(number: int): Option[bool] =
  if number == anything: none(bool) else: some(number != 0)

func toNumber[T](number: int; kind: typedesc[T]): Option[T] =
  if number == anything: none(T) else: some(T(number))

func argument(memory: OriginalMemory; registers: Registers; number: int): int =
  ## One of the numbers on the stack.
  memory.read(registers[esp] + uint32(4 * number), int8)

func readRequest(memory: OriginalMemory; registers: Registers): Request =
  ## `ecx` is the club; the rest is on the stack.
  template argument(number: int): int = memory.argument(registers, number)
  Request(dateAt: [registers[eax], registers[edx], registers[ebx]],
          search: FixtureSearch(club: toNumber(registers.readShort(ecx), ClubId),
                                withNationalTeam: argument(1).toChoice,
                                withHuman: argument(2).toChoice, isFriendly: argument(3).toChoice,
                                competition: toNumber(argument(4), CompetitionId),
                                round: toNumber(argument(5), int)),
          direction: (if argument(6) == forwardStep: forward else: backward),
          wantsDays: argument(7) != 0)

func readDate(memory: OriginalMemory; places: array[3, Address]): Date =
  Date(day: int(memory.read(places[0], uint8)), month: int(memory.read(places[1], uint8)),
       year: firstYear + int(memory.read(places[2], uint8)))

proc writeDate(memory: OriginalMemory; places: array[3, Address]; date: Date) =
  for i, part in [date.day, date.month, date.year - firstYear]:
    memory.write(places[i], uint8(part))

func newFixtureReader*(partial: PartialGame; memory: OriginalMemory; needsTeams: bool): FixturesOn =
  ## The matches of each day, and what the search has to know of the teams, if that is something.
  result = proc (date: Date; club: Option[ClubId]): seq[Fixture] =
    result = memory.readFixtures(date, club)
    if needsTeams:
      for fixture in result:
        {.cast(noSideEffect).}: # the game stays the same, only ChampyToo's copy changes
          for club in fixture.teams: partial.refreshLedClub(club)

func readDaySearch(memory: OriginalMemory; registers: Registers): FixtureSearch =
  ## The same for a single day, whose date is in `eax` and `edx`.
  template argument(number: int): int = memory.argument(registers, number)
  FixtureSearch(club: toNumber(registers.readShort(ebx), ClubId),
                withNationalTeam: registers.readByte(ecx).toChoice,
                withHuman: argument(1).toChoice, isFriendly: argument(2).toChoice,
                competition: toNumber(argument(3), CompetitionId),
                round: toNumber(argument(4), int))

func readFixturesFor(partial: PartialGame; memory: OriginalMemory;
                     search: FixtureSearch): FixturesOn =
  ## The matches of each day, with what the search has to know of the teams.
  let needsTeams = search.withNationalTeam.isSome or search.withHuman.isSome
  partial.newFixtureReader(memory, needsTeams)

func readDay(registers: Registers): Date =
  ## A day of this season. In which year it is does not matter.
  Date(day: int(registers[eax] and 0xFF), month: int(registers[edx] and 0xFF), year: firstYear)

proc findOnDays(computer: Computer; partial: PartialGame) =
  ## Take over the questions about a single day.
  computer.standInFor(findOnDayAt, stackArguments = 4,
                      standIn = proc (computer: Computer; registers: Registers): int32 =
    let memory = computer.memory
    let search = memory.readDaySearch(registers)
    partial.refreshFacts
    if search.competition.isSome: partial.refresh(search.competition.get)
    let fixture = search.findOn(registers.readDay, partial.game,
                                partial.readFixturesFor(memory, search))
    if fixture.isSome: int32(fixture.get.place) else: nothing)
  computer.standInFor(countOnDayAt, proc (computer: Computer; registers: Registers): int32 =
    int32(computer.memory.countFixtures(registers.readDay)))

proc findFirstLegs(computer: Computer; partial: PartialGame) =
  ## Take over the question how the first leg ended. It is asked with the round of that leg.
  computer.standInFor(readFirstLegAt, stackArguments = 2,
                      standIn = proc (computer: Computer; registers: Registers) =
    let memory = computer.memory
    let search = FixtureSearch(club: some(ClubId(registers.readShort(ebx))),
                               competition: some(CompetitionId(registers[eax] and 0xFF)),
                               round: some(int(registers[edx] and 0xFF)))
    partial.refreshFacts
    partial.refresh(search.competition.get)
    let goals = search.findLastResult(partial.game, partial.readFixturesFor(memory, search))
    for side, count in goals:
      memory.write(memory.read(registers[esp] + uint32(4 * (ord(side) + 1)), Address),
                   uint8(count)))

proc findFixtures*(computer: Computer) =
  ## Take over the search from now on. It is asked for thousands of times a day.
  let partial = computer.memory.newPartialGame
  computer.findOnDays(partial)
  computer.findFirstLegs(partial)
  computer.standInFor(findNextFixtureAt, stackArguments = argumentCount,
                      standIn = proc (computer: Computer; registers: Registers): int32 =
    let memory = computer.memory
    let request = memory.readRequest(registers)
    let search = request.search
    if search.isFriendly.isSome: partial.refreshFacts
    if search.competition.isSome: partial.refresh(search.competition.get)
    let limit = if request.wantsDays: some(mostDaysAhead) else: none(int)
    let found = search.findNext(memory.readDate(request.dateAt), request.direction, limit,
                                partial.game, partial.readFixturesFor(memory, search))
    memory.writeDate(request.dateAt, found.date)
    if found.fixture.isNone: nothing
    elif request.wantsDays: int32(found.days)
    else: int32(found.fixture.get.place))

# --- Fixture list ---
# The matches of the season, and the competitions that a team is in, as the original finds them.

template lookAhead(computer: Computer; needsTeams: bool; question: untyped): untyped =
  ## Ask a rule about the calendar of the `game`, which it finds with `fixturesOn`.
  let partial = computer.memory.newPartialGame
  partial.refreshFacts
  let fixturesOn {.inject.} = partial.newFixtureReader(computer.memory, needsTeams)
  template game: untyped {.inject.} = partial.game
  question

proc hasSeasonMatchLeft*(computer: Computer; today: Date): bool =
  computer.lookAhead(needsTeams = false): game.hasSeasonMatchLeft(today, fixturesOn)

proc countDaysToPersonsCountry*(computer: Computer; today: Date): Option[int] =
  computer.lookAhead(needsTeams = true): game.countDaysToPersonsCountry(today, fixturesOn)

proc hasPersonsMatch*(computer: Computer; date: Date): bool =
  computer.lookAhead(needsTeams = true): game.hasPersonsMatch(date, fixturesOn)

proc findLinks(memory: OriginalMemory; game: Game; team: ClubId): List[CompetitionId, Links] =
  ## What a team has to do with each competition.
  result.items.setLen(game.competitions.len)
  for (direction, link) in {forward: hasMatchAhead, backward: hadMatch}:
    for match in FixtureSearch(club: some(team)).listAll(game.today.get, direction, game,
        proc (date: Date; club: Option[ClubId]): seq[Fixture] = memory.readFixtures(date, club)):
      for id in game.partsWith(match.competition): result[id].incl link
  for id, links in result.items.mpairs:
    let competition = CompetitionId(id)
    if memory.findTablePlace(team, competition).isSome: links.incl hasTable
    if memory.isInRound(team, competition): links.incl isInRound
    if team in memory.readEntrants(competition): links.incl isEntered

proc listCompetitions*(computer: Computer; team: ClubId; withTable: bool): seq[CompetitionId] =
  ## Those that a team is in, the most important one first; all, or only those with a table.
  let partial = computer.memory.newPartialGame
  partial.refreshFacts
  partial.refreshCompetitions
  partial.game.listEntered(computer.memory.findLinks(partial.game, team), withTable)
