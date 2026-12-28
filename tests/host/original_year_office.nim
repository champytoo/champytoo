## Who does what a day brings: routines of the original's program, or what stands in for them.
##
## Each one is begun as if the original's own main routine had called it, and returns to the same
## place there. That is where a saved game goes on, whoever saved it. What a plan says is where that
## routine keeps it, too.

import std/strutils
import mode/football_year
import original_saves/original_memory
import ui/[day_notes, display]
import computer, fixture_list, layout, led_teams, live_calendar, live_game, new_names_bridge,
    page_display, photos, processor, stand_ins

type
  OriginalYearOffice* = ref object of YearOffice
    computer: Computer
    display: Display
  Opening* = object
    ## What the program was told when it was started.
    isAutomatic*: bool ## nobody plays
    keepsOutput*: bool ## Is what it prints kept in a file?
  Routine = object
    ## What the main routine calls for a step.
    start, returnsTo: Address
    argument: int ## in `eax`

const
  startGameAt = 0x44C94'u32
  startedAt* = 0x101C6'u32 ## where it returns to
  routines: array[DayStep, Routine] = [
    newSeasonBegins: Routine(start: 0x46B38, returnsTo: 0x1020B),
    competitionsGoOn: Routine(start: 0x31EE0, returnsTo: 0x10214),
    clubsLiveOn: Routine(start: 0x7B000, returnsTo: 0x10219),
    playersLiveOn: Routine(start: 0x62984, returnsTo: 0x1021E),
    boardsDecide: Routine(start: 0x508E8, returnsTo: 0x10223),
    nextMatchesAreTold: Routine(start: 0x43874, returnsTo: 0x10228),
    countriesNameSquads: Routine(start: 0x4C400, returnsTo: 0x10233, argument: 0),
    clubsLookForPlayers: Routine(start: 0x7BB28, returnsTo: 0x1023C),
    newYearIsSaved: Routine(start: 0x45B48, returnsTo: 0x1026C, argument: 4),
    dayIsPlanned: Routine(),
    menuOpens: Routine(start: 0x106F4, returnsTo: 0x1042A),
    squadsAreChecked: Routine(start: 0x4C400, returnsTo: 0x10434, argument: 1),
    menuCloses: Routine(),
    seasonIsSaved: Routine(start: 0x45B48, returnsTo: 0x104A1, argument: 3),
    longGameIsSaved: Routine(start: 0x45B48, returnsTo: 0x104FC, argument: 2),
    matchesAreMoved: Routine(start: 0x44414, returnsTo: 0x1051B),
    matchesArePlayed: Routine(start: 0x53290, returnsTo: 0x10520),
    tablesAreOrdered: Routine(start: 0x6A028, returnsTo: 0x10525),
    moreMatchesAreMoved: Routine(start: 0x44414, returnsTo: 0x10544),
    talksGoOn: Routine(start: 0x7C590, returnsTo: 0x10549),
    awardsOfMonthAreGiven: Routine(start: 0x29CC0, returnsTo: 0x10583),
    awardsOfMonthAreShown: Routine(start: 0x291BC, returnsTo: 0x10588),
    belgiansFinish: Routine(start: 0xB9BD0, returnsTo: 0x105A1),
    dutchFinish: Routine(start: 0xB7180, returnsTo: 0x105AF),
    spaniardsFinish: Routine(start: 0xB465C, returnsTo: 0x105BD),
    awardsOfYearAreGiven: Routine(start: 0x280AC, returnsTo: 0x105C2),
    awardsOfYearAreShown: Routine(start: 0x26558, returnsTo: 0x105C7),
    gameIsOver: Routine(),
    seasonEnds: Routine(start: 0x46F38, returnsTo: 0x105FB),
    booksAreClosed: Routine(start: 0x48690, returnsTo: 0x1060F),
    dayEnds: Routine()]

  # From `esp`, in the main routine.
  endsYearAt = 0x14'u32
  endsSeasonAt = 0x18'u32
  waitsForPlayerAt = 0xA44961'u32.listed

  programTitle = "Championship Manager 97-98"
  programTitleAt = 0x8BC9A0'u32.listed ## which pages have as their heading
  fileEndingAt = (listed: 0xE1CE4'u32.listed, used: 0xA06EE4'u32.listed)
  hasMenuKeyAt = 0xA4497A'u32.listed
  reopenFileAt = 0xBDB5A'u32
  writingAt = 0xE1D28'u32.listed ## the letter with which files are opened to be written
  outputAt = 0xF6C66'u32.listed ## what the program prints on the console
  outputNames = [0xE1D24'u32.listed, 0xE1D1C'u32.listed] ## nowhere, and a file
  prepareMouseAt = 0x12CF0'u32
  readKeyAt = 0x139E8'u32
  menuKey = 'M'
  farewellAt = 0x13238'u32

proc newYearOffice*(computer: Computer; display: Display): OriginalYearOffice =
  OriginalYearOffice(computer: computer, display: display)

iterator returns*(office: YearOffice): tuple[step: DayStep, place: Address] =
  ## Where the program gets to when a step is done.
  for step, routine in routines:
    if routine.returnsTo != 0: yield (step, routine.returnsTo)

func answer(office: OriginalYearOffice): int = int(office.computer.processor[eax] and 0xFF)
  ## What the last routine has returned.

proc prepare(office: OriginalYearOffice; opening: Opening) =
  ## Get the computer ready: the mouse, the notes and the random numbers.
  let (computer, memory) = (office.computer, office.computer.memory)
  memory.write(hasMenuKeyAt, 0'u8)
  memory.keepBehindPages(false)
  memory.write(fileEndingAt.used, memory.read(fileEndingAt.listed, uint32))
  memory.writeBytes(programTitleAt, programTitle & "\0")
  computer.call(reopenFileAt, {eax: int(outputNames[ord(opening.keepsOutput)]),
                               edx: int(writingAt), ebx: int(outputAt)})
  computer.call(prepareMouseAt, noRegisters)
  computer.restartRandom
  office.keepPlan(DayPlan())

proc open*(office: OriginalYearOffice; opening: Opening) =
  ## Start the program, with its first menu. When there is a game, `goOnAfterStart` is called.
  office.prepare(opening)
  office.computer.beginRoutine(startGameAt, {eax: ord(opening.isAutomatic)}, startedAt)

func findRoutine*(step: DayStep; today: Date): tuple[start: Address,
                                                     registers: seq[(Register, int)]] =
  ## The routine that does a step, and what it is told.
  let routine = routines[step]
  let registers =
    if step in {matchesAreMoved, moreMatchesAreMoved}:
      @[(eax, today.day), (edx, today.month), (ebx, today.year - firstYear)]
    else: @[(eax, routine.argument)]
  (routine.start, registers)

method begin(office: OriginalYearOffice; step: DayStep) =
  let (start, registers) = step.findRoutine(office.computer.memory.readToday.get)
  office.computer.beginRoutine(start, registers, routines[step].returnsTo)

func isSet(memory: OriginalMemory; place: Address): bool = memory.read(place, uint8) != 0

method readDay(office: OriginalYearOffice): YearDay =
  let memory = office.computer.memory
  let frame = office.computer.processor[esp]
  result = memory.readYearDay
  result.hasPerson = memory.listLedTeams.len > 0
  result.plan = DayPlan(endsSeason: memory.isSet(frame + endsSeasonAt),
                        endsYear: memory.isSet(frame + endsYearAt),
                        waitsForPlayer: memory.isSet(waitsForPlayerAt))

method keepPlan(office: OriginalYearOffice; plan: DayPlan) =
  let memory = office.computer.memory
  let frame = office.computer.processor[esp]
  for (place, isTrue) in [(frame + endsSeasonAt, plan.endsSeason),
                          (frame + endsYearAt, plan.endsYear),
                          (waitsForPlayerAt, plan.waitsForPlayer)]:
    memory.write(place, uint8(isTrue))

method lookAhead(office: OriginalYearOffice; today: Date): Outlook =
  let computer = office.computer
  let key = char(computer.call(readKeyAt, {eax: 0}) and 0xFF)
  Outlook(hasMatches: computer.hasSeasonMatchLeft(today), wantsMenu: key.toUpperAscii == menuKey,
          hasMatchToday: computer.hasPersonsMatch(today),
          daysToCountry: computer.countDaysToPersonsCountry(today))

method hasPersonalMatch(office: OriginalYearOffice; date: Date): bool =
  office.computer.hasPersonsMatch(date)

method hasEverybodyNamedSquads(office: OriginalYearOffice): bool = office.answer != 0

method leave(office: OriginalYearOffice; title, text: string) =
  office.computer.showMessage(Message(heading: programTitle, title: title, text: text))
  office.computer.memory.writeBytes(textPlace, "End of game\0")
  office.computer.call(farewellAt, {eax: int(textPlace)})

method turnPage(office: OriginalYearOffice; today: Date) =
  let memory = office.computer.memory
  let tomorrow = today.dayAfter
  memory.beginDay(tomorrow)
  if tomorrow.day == 1: memory.forgetTransfers(tomorrow.month)
  let note = office.display.lettering.showDay(tomorrow)
  office.display.addNote(note.page, note.area)
