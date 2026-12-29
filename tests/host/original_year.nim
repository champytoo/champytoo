## Who does what a day brings, in the place of the original's main routine.

import std/strutils
import addresses, computer, fixtures_bridge, live_game, page_display, player_bridges, processor
import original_saves/original_memory
import play/days/football_year
import ui/[display, notices]

# --- Original year ---
# Who does what a day brings: routines of the original's program, or what stands in for them.
#
# Each one is begun as if the original's own main routine had called it, and returns to the same
# place there. That is where a saved game goes on, whoever saved it. What a plan says is where that
# routine keeps it, too.

type
  OriginalYear* = ref object of FootballYear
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
  startedAt* = 0x101C6'u32 ## where it returns to
  routines: array[DayStep, Routine] = [
    newSeasonBegins: Routine(start: startSeasonAt, returnsTo: 0x1020B),
    competitionsGoOn: Routine(start: playTodayAt, returnsTo: 0x10214),
    clubsLiveOn: Routine(start: passClubDayAt, returnsTo: 0x10219),
    playersLiveOn: Routine(start: passPlayerDayAt, returnsTo: 0x1021E),
    boardsDecide: Routine(start: passJobDayAt, returnsTo: 0x10223),
    nextMatchesAreTold: Routine(start: tellNextMatchesAt, returnsTo: 0x10228),
    countriesNameSquads: Routine(start: nameSquadsAt, returnsTo: 0x10233, argument: 0),
    clubsLookForPlayers: Routine(start: goShoppingAt, returnsTo: 0x1023C),
    newYearIsSaved: Routine(start: 0x45B48, returnsTo: 0x1026C, argument: 4),
    dayIsPlanned: Routine(),
    menuOpens: Routine(start: mainMenuAt, returnsTo: 0x1042A),
    squadsAreChecked: Routine(start: nameSquadsAt, returnsTo: 0x10434, argument: 1),
    menuCloses: Routine(),
    seasonIsSaved: Routine(start: 0x45B48, returnsTo: 0x104A1, argument: 3),
    longGameIsSaved: Routine(start: 0x45B48, returnsTo: 0x104FC, argument: 2),
    matchesAreMoved: Routine(start: moveMatchesAt, returnsTo: 0x1051B),
    matchesArePlayed: Routine(start: playMatchesAt, returnsTo: 0x10520),
    tablesAreOrdered: Routine(start: orderTablesAt, returnsTo: 0x10525),
    moreMatchesAreMoved: Routine(start: moveMatchesAt, returnsTo: 0x10544),
    talksGoOn: Routine(start: goOnWithTalksAt, returnsTo: 0x10549),
    awardsOfMonthAreGiven: Routine(start: giveMonthlyAwardsAt, returnsTo: 0x10583),
    awardsOfMonthAreShown: Routine(start: showMonthlyAwardsAt, returnsTo: 0x10588),
    belgiansFinish: Routine(start: finishBelgiumAt, returnsTo: 0x105A1),
    dutchFinish: Routine(start: finishNetherlandsAt, returnsTo: 0x105AF),
    spaniardsFinish: Routine(start: finishSpainAt, returnsTo: 0x105BD),
    awardsOfYearAreGiven: Routine(start: giveAnnualAwardsAt, returnsTo: 0x105C2),
    awardsOfYearAreShown: Routine(start: showAnnualAwardsAt, returnsTo: 0x105C7),
    seasonEnds: Routine(start: endSeasonAt, returnsTo: 0x105FB),
    booksAreClosed: Routine(start: closeBooksAt, returnsTo: 0x1060F),
    dayEnds: Routine()]

  # From `esp`, in the main routine.
  endsYearAt = 0x14'u32
  endsSeasonAt = 0x18'u32

  programTitle = "Championship Manager 97-98"
  programTitleAt = 0x8BC9A0'u32.listed ## which pages have as their heading
  fileEndingAt = (listed: 0xE1CE4'u32.listed, used: 0xA06EE4'u32.listed)
  hasMenuKeyAt = 0xA4497A'u32.listed
  reopenFileAt = 0xBDB5A'u32
  writingAt = 0xE1D28'u32.listed ## the letter with which files are opened to be written
  outputAt = 0xF6C66'u32.listed ## what the program prints on the console
  outputNames = [0xE1D24'u32.listed, 0xE1D1C'u32.listed] ## nowhere, and a file
  prepareMouseAt = 0x12CF0'u32
  menuKey = 'M'

proc newOriginalYear*(computer: Computer; display: Display): OriginalYear =
  OriginalYear(computer: computer, display: display)

iterator returns*(year: FootballYear): tuple[step: DayStep; place: Address] =
  ## Where the program gets to when a step is done.
  for step, routine in routines:
    if routine.returnsTo != 0: yield (step, routine.returnsTo)

func answer(year: OriginalYear): int = int(year.computer.processor[eax] and 0xFF)
  ## What the last routine has returned.

proc prepare(year: OriginalYear; opening: Opening) =
  ## Get the computer ready: the mouse, the notes and the random numbers.
  let (computer, memory) = (year.computer, year.computer.memory)
  memory.write(hasMenuKeyAt, 0'u8)
  memory.keepBehindPages(false)
  memory.write(fileEndingAt.used, memory.read(fileEndingAt.listed, uint32))
  memory.writeBytes(programTitleAt, programTitle & "\0")
  computer.call(reopenFileAt, {eax: int(outputNames[ord(opening.keepsOutput)]),
                               edx: int(writingAt), ebx: int(outputAt)})
  computer.call(prepareMouseAt, noRegisters)
  computer.restartRandom
  year.keepPlan(DayPlan())

proc open*(year: OriginalYear; opening: Opening) =
  ## Start the program, with its first menu. When there is a game, `goOnAfterStart` is called.
  year.prepare(opening)
  year.computer.beginRoutine(startGameAt, {eax: ord(opening.isAutomatic)}, startedAt)

func findRoutine*(step: DayStep; today: Date): tuple[start: Address;
                                                     registers: seq[(Register, int)]] =
  ## The routine that does a step, and what it is told.
  let routine = routines[step]
  let registers =
    if step in {matchesAreMoved, moreMatchesAreMoved}:
      @[(eax, today.day), (edx, today.month), (ebx, today.year - firstYear)]
    else: @[(eax, routine.argument)]
  (routine.start, registers)

method begin(year: OriginalYear; step: DayStep) =
  let (start, registers) = step.findRoutine(year.computer.memory.readToday.get)
  year.computer.beginRoutine(start, registers, routines[step].returnsTo)

func isSet(memory: OriginalMemory; place: Address): bool = memory.read(place, uint8) != 0

method readDay(year: OriginalYear): YearDay =
  let memory = year.computer.memory
  let frame = year.computer.processor[esp]
  result = memory.readYearDay
  result.hasPerson = memory.listLedTeams.len > 0
  result.plan = DayPlan(endsSeason: memory.isSet(frame + endsSeasonAt),
                        endsYear: memory.isSet(frame + endsYearAt),
                        waitsForPlayer: memory.isSet(waitsForPlayerAt))

method keepPlan(year: OriginalYear; plan: DayPlan) =
  let memory = year.computer.memory
  let frame = year.computer.processor[esp]
  for (place, isTrue) in [(frame + endsSeasonAt, plan.endsSeason),
                          (frame + endsYearAt, plan.endsYear),
                          (waitsForPlayerAt, plan.waitsForPlayer)]:
    memory.write(place, uint8(isTrue))

method lookAhead(year: OriginalYear; today: Date): Outlook =
  let computer = year.computer
  let key = char(computer.call(readKeyAt, {eax: 0}) and 0xFF)
  Outlook(hasMatches: computer.hasSeasonMatchLeft(today), wantsMenu: key.toUpperAscii == menuKey,
          hasMatchToday: computer.hasPersonsMatch(today),
          daysToCountry: computer.countDaysToPersonsCountry(today))

method hasPersonalMatch(year: OriginalYear; date: Date): bool =
  year.computer.hasPersonsMatch(date)

method hasEverybodyNamedSquads(year: OriginalYear): bool = year.answer != 0

method turnPage(year: OriginalYear; today: Date) =
  let memory = year.computer.memory
  let tomorrow = today.dayAfter
  memory.beginDay(tomorrow)
  if tomorrow.day == 1: memory.forgetTransfers(tomorrow.month)
  let note = year.display.lettering.showDay(tomorrow)
  year.display.addNote(note.page, note.area)

# --- Year bridge ---
# The program's own course from day to day, in the place of the original's main routine.

const
  mainBegunAt = 0x10017'u32 ## the main routine has made room for what it remembers
  automaticGames = ["auto", "eng", "sco", "ita", "ger", "fra", "spa", "hol", "bel", "por"]
  outputToFile = "diag"

proc readOpening(computer: Computer): Opening =
  ## The words behind the name of the program. `eax` counts them all, `edx` has where they are.
  let memory = computer.memory
  let list = computer.processor[edx]
  result = Opening()
  for number in 1 ..< int(computer.processor[eax]):
    let word = memory.readText(memory.read(list + uint32(4 * number), Address))
    if word in automaticGames: result.isAutomatic = true
    if word == outputToFile: result.keepsOutput = true

proc liveOn(computer: Computer; year: FootballYear; done: DayStep; place: Address) =
  computer.takeOverAt(place, proc () = year.goOn(done))

proc runYears*(computer: Computer; display: Display) =
  ## Take over from the start of the program on.
  let year = computer.newOriginalYear(display)
  computer.takeOverAt(mainBegunAt, proc () = year.open(computer.readOpening))
  computer.takeOverAt(startedAt, proc () =
    year.goOnAfterStart(isSavedGame = (computer.processor[eax] and 0xFF) == 1))
  for step, place in year.returns: computer.liveOn(year, step, place)
