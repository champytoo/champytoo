## The search for a match by its date, in the place of the original's.

import std/options
import ../sim/[fixtures, games]
import computer, guest_memory, layout, live_fixtures, partial_game, processor, stand_ins

const
  findNextFixtureAt* = 0x40FDC'u32
  findOnDayAt* = 0x40CC4'u32
  countOnDayAt* = 0x40C84'u32
  readFirstLegAt* = 0x410C8'u32
  anything = -1
  forwardStep = 1
  mostDaysAhead* = 50 ## that a search looks for how far away a match is
  firstYear = 1900
  argumentCount = 7
  nothing = -1

type
  Request = object
    ## What the original asks for. A date is in three bytes: `eax`, `edx` and `ebx` have the
    ## addresses of the day, the month and the year.
    dateAt: array[3, Address]
    search: FixtureSearch
    direction: Direction
    wantsDays: bool ## how many until then, up to 50, and not which match of the day

func toChoice(number: int): Option[bool] =
  if number == anything: none(bool) else: some(number != 0)

func toNumber[T](number: int; kind: typedesc[T]): Option[T] =
  if number == anything: none(T) else: some(T(number))

func readRequest(memory: GuestMemory; registers: Registers): Request =
  ## `ecx` is the club; the rest is on the stack.
  func argument(number: int): int =
    memory.read(registers[esp] + uint32(4 * number), int8)
  Request(dateAt: [registers[eax], registers[edx], registers[ebx]],
          search: FixtureSearch(club: toNumber(registers.readShort(ecx), ClubId),
                                withNationalTeam: argument(1).toChoice,
                                withHuman: argument(2).toChoice, isFriendly: argument(3).toChoice,
                                competition: toNumber(argument(4), CompetitionId),
                                round: toNumber(argument(5), int)),
          direction: (if argument(6) == forwardStep: forward else: backward),
          wantsDays: argument(7) != 0)

func readDate(memory: GuestMemory; places: array[3, Address]): Date =
  Date(day: int(memory.read(places[0], uint8)), month: int(memory.read(places[1], uint8)),
       year: firstYear + int(memory.read(places[2], uint8)))

proc writeDate(memory: GuestMemory; places: array[3, Address]; date: Date) =
  for i, part in [date.day, date.month, date.year - firstYear]:
    memory.write(places[i], uint8(part))

func newFixtureReader*(partial: PartialGame; memory: GuestMemory; needsTeams: bool): FixturesOn =
  ## The matches of each day, and what the search has to know of the teams, if that is something.
  result = proc (date: Date; club: Option[ClubId]): seq[Fixture] =
    result = memory.readFixtures(date, club)
    if needsTeams:
      for fixture in result:
        {.cast(noSideEffect).}: # the game stays the same, only the port's copy changes
          for club in fixture.teams: partial.refreshLedClub(club)

func readDaySearch(memory: GuestMemory; registers: Registers): FixtureSearch =
  ## The same for a single day, whose date is in `eax` and `edx`.
  func argument(number: int): int =
    memory.read(registers[esp] + uint32(4 * number), int8)
  FixtureSearch(club: toNumber(registers.readShort(ebx), ClubId),
                withNationalTeam: int(cast[int8](registers[ecx] and 0xFF)).toChoice,
                withHuman: argument(1).toChoice, isFriendly: argument(2).toChoice,
                competition: toNumber(argument(3), CompetitionId),
                round: toNumber(argument(4), int))

func readFixturesFor(partial: PartialGame; memory: GuestMemory;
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
                      standIn = proc (computer: Computer; registers: Registers): int32 =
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
    if found.fixture.isNone: -1
    elif request.wantsDays: int32(found.days)
    else: int32(found.fixture.get.place))
