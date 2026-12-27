## The search for a match by its date, in the place of the original's.

import std/options
import ../sim/[fixtures, games]
import computer, guest_memory, layout, live_fixtures, partial_game, processor, stand_ins

const
  findNextFixtureAt* = 0x40FDC'u32
  anything = -1
  forwardStep = 1
  mostDays = 50
  firstYear = 1900
  argumentCount = 7

type
  Request = object
    ## What the original asks for. A date is in three bytes: `eax`, `edx` and `ebx` have the
    ## addresses of the day, the month and the year.
    dateAt: array[3, Address]
    search: FixtureSearch
    direction: Direction
    wantsDays: bool ## how many until then, up to 50, and not which match of the day

func readRequest(memory: GuestMemory; registers: Registers): Request =
  ## `ecx` is the club; the rest is on the stack.
  func argument(number: int): int =
    memory.read(registers[esp] + uint32(4 * number), int8)
  func toChoice(number: int): Option[bool] =
    if number == anything: none(bool) else: some(number != 0)
  func toNumber[T](number: int; kind: typedesc[T]): Option[T] =
    if number == anything: none(T) else: some(T(number))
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

func readFixturesFor(partial: PartialGame; memory: GuestMemory; request: Request): FixturesOn =
  ## The matches of each day, with what the search has to know of the teams.
  let needsTeams = request.search.withNationalTeam.isSome or request.search.withHuman.isSome
  result = proc (date: Date; club: Option[ClubId]): seq[Fixture] =
    result = memory.readFixtures(date, club)
    if needsTeams:
      for fixture in result:
        {.cast(noSideEffect).}: # the game stays the same, only the port's copy changes
          for club in [fixture.home, fixture.away]: partial.refreshLedClub(club)

proc findFixtures*(computer: Computer) =
  ## Take over the search from now on. It is asked for thousands of times a day.
  let partial = computer.memory.newPartialGame
  computer.standInFor(findNextFixtureAt, stackArguments = argumentCount,
                      standIn = proc (computer: Computer; registers: Registers): int32 =
    let memory = computer.memory
    let request = memory.readRequest(registers)
    let search = request.search
    if search.isFriendly.isSome: partial.refreshFacts
    if search.competition.isSome: partial.refresh(search.competition.get)
    let limit = if request.wantsDays: some(mostDays) else: none(int)
    let found = search.findNext(memory.readDate(request.dateAt), request.direction, limit,
                                partial.game, partial.readFixturesFor(memory, request))
    memory.writeDate(request.dateAt, found.date)
    if found.fixture.isNone: -1
    elif request.wantsDays: int32(found.days)
    else: int32(found.fixture.get.place))
