## A step of a day, done by a world and by the original in the same state.

import std/[monotimes, options, os, sequtils, strutils, tables, times]
import differences, display_logs, known_runs, lone_days, original_alone, pairs, states
import ../host/[addresses, computer, devices, live_game, original_year, page_display,
                player_bridges, processor, slots]
import app/shown_game
import io/[comments_file, stored_values, texts]
import original_saves/[competition_reader, original_memory]
import play/doors
import play/matches/match_host
import play/teams/[opened_pages, team_pages]
import ui/[display, letters, notices, page]
import play/days/everybody except Player
import play/days/football_year except Player
import sim/games except Player
import sim/matches/contests except EventKind, Player
import world/worlds except Player
from prepared_teams import setDay
from player import Player, close, computer, doneControl, gameFolder, has, perform, press
from walks import walkOn
from io/game_files import commentaryFile

# --- Lucky display ---
# A display of the host for a world. Some pages choose a photo by chance, with the random numbers
# of the game, which are the world's then.

type LuckyDisplay* = ref object of Display
  game*: ShownGame ## that knows the world, or else the screen's game is asked
  titles*: CountTable[string] ## of the messages that were shown
  lastTitle*, lastText*: string
  turnsBackClock*: bool
    ## Each minute of a match begins at the same time. The original looks at its clock at other
    ## moments too, and a wait can take one look more or less depending on when it began.
  hasLooked: bool ## for a click, since somebody last asked for the time
  log*: DisplayLog ## of all that is done, if it is to be kept
  screen: Computer
  world: World
  shown: Display

const oldQuestion = "Quit and return to DOS/Windows ?"
  ## The port goes back to the first menu instead, and says so.

proc turnBack*(clock: var Clock) =
  ## Let the program have run for only a minute. The original's clock begins anew after twelve
  ## hours, and whoever waits then waits for ever.
  let minute = initDuration(minutes = 1)
  clock.continueFrom(($clock).split[0] & " " & $minute.inNanoseconds)

proc newLuckyDisplay*(screen: Computer; world: World): LuckyDisplay =
  let shown = screen.newHostDisplay
  LuckyDisplay(screen: screen, world: world, shown: shown, lettering: shown.lettering,
               settings: shown.settings)

proc passLuck(display: LuckyDisplay) =
  ## Something may have been left to chance since the page was shown.
  display.screen.memory.writeRandom(display.world.random)

proc takeLuck(display: LuckyDisplay) =
  ## Go on with what the page has left of it.
  let random = display.screen.memory.readRandom
  if random != display.world.random: display.log.note(luckChanged, int(random.state))
  display.world.random = random

template noted(display: LuckyDisplay; question: untyped): untyped =
  ## The answer of the screen, written down.
  let answer = question
  display.log.note(answer)
  answer

method show(display: LuckyDisplay; page: Page) =
  display.passLuck
  display.shown.show(page)
  display.takeLuck

method change(display: LuckyDisplay; page: Page) = display.shown.change(page)

method forget(display: LuckyDisplay; number: int) = display.shown.forget(number)

method letPlayersOpen(display: LuckyDisplay; canOpen: bool) = display.shown.letPlayersOpen(canOpen)

method letClubsOpen(display: LuckyDisplay; canOpen: bool) = display.shown.letClubsOpen(canOpen)

method wasRightButton(display: LuckyDisplay): bool = display.noted(display.shown.wasRightButton)

method wasLeftHalf(display: LuckyDisplay): bool = display.noted(display.shown.wasLeftHalf)

method isPressed(display: LuckyDisplay): bool =
  display.passLuck
  display.hasLooked = true
  display.noted(display.shown.isPressed)

method waitForRelease(display: LuckyDisplay) = display.shown.waitForRelease

method askForKey(display: LuckyDisplay; typed: string): TypedKey =
  display.noted(display.shown.askForKey(typed))

method addNote(display: LuckyDisplay; page: Page; area: Area) = display.shown.addNote(page, area)

method pressedKey(display: LuckyDisplay): Option[char] =
  display.passLuck
  result = display.shown.pressedKey
  display.log.note(result.map(proc (key: char): int = ord(key)))

method finish(display: LuckyDisplay) = display.shown.finish

method ask(display: LuckyDisplay; ignored: Option[int]): int =
  display.passLuck
  display.noted(some(display.shown.ask(ignored))).get

method askFor(display: LuckyDisplay; patience: Option[Duration]): Option[int] =
  display.passLuck
  display.noted(display.shown.askFor(patience))

method look(display: LuckyDisplay): Option[int] =
  display.passLuck
  display.noted(display.shown.look)

method askWhereDropped(display: LuckyDisplay; ranges: DragRanges): Option[int] =
  ## While something is dragged the original draws random numbers, whatever for.
  result = display.shown.askWhereDropped(ranges)
  display.log.note(result)
  display.takeLuck

method isDraggable(display: LuckyDisplay; number: int): bool =
  display.noted(display.shown.isDraggable(number))

method time(display: LuckyDisplay): Duration =
  ## During a wait, somebody looks for a click before each look at the time.
  display.passLuck
  if display.turnsBackClock and not display.hasLooked: display.screen.clock.turnBack
  display.hasLooked = false
  result = display.shown.time
  display.log.noteTime(result)

method letPass(display: LuckyDisplay; time: Duration) =
  display.passLuck
  display.shown.letPass(time)

method address(display: LuckyDisplay; message: Message; answers: Answers): Letter =
  var message = message
  if message.title == "Quit Game": message.text = oldQuestion
  (display.lastTitle, display.lastText) = (message.title, message.text)
  display.titles.inc message.title
  if display.game != nil: display.game.address(message, answers)
  else: display.shown.address(message, answers)

method isTold(display: LuckyDisplay; message: Message): bool =
  message != noPrinter() and display.noted(display.shown.isTold(message))

# --- World days ---
# A step of a day, done by the original alone, or by the hosted game, and by a world in the same
# state.
#
# Both show their pages in a computer of their own, so that those can be compared too. The second
# computer is nothing but a screen: all else is in the world. A `comparedTest` often needs only it.

type
  WorldDays* = ref object
    pages: Pair
    world*: World
    display*: LuckyDisplay ## where the world shows its pages
    timeInWorld*: Duration ## without the pages

const
  (showSquadAt*, showPlayerAt*) = (0x76154'u32, 0x5EC60'u32)
  mostPages = 2000
  (notesAt, keptNotesAt, notesSize) = (0x162'u32, 0x164'u32, 2) ## of a player: is he available?
  mostSteps = 400 ## of a walk

proc note(world: World) = note(toStored(world[]))
  ## Note all of it, as something that is compared.

proc newWorldDays*(path: string; prepare: proc (memory: OriginalMemory) = nil;
                   created: World = nil; hosted = originalOnly): WorldDays =
  ## Both in the state of a snapshot, which `prepare` may change. The world is read from there too,
  ## if there is none that was `created` in the same state. The `hosted` game is the original alone,
  ## as a mistake in what both take from the port would not show.
  let pages = restorePair(path, original = hosted, mayBeAhead = true)
  if prepare != nil:
    for player in pages.players: prepare(player.computer.memory)
  pages.prepareOriginal
  let screen = pages.port.computer
  let world = if created == nil: screen.readWorld else: created
  world.note
  WorldDays(pages: pages, world: world, display: screen.newLuckyDisplay(world))

proc openBy*(days: WorldDays; doors: Doors) =
  ## Let a click on a name in the world open its page through these doors.
  let screen = days.pages.port.computer
  proc open(routine: Address; kind: EventKind; door: proc (number: int) {.gcsafe.}) =
    screen.standInFor(routine, proc (computer: Computer; registers: Registers) =
      days.display.log.note(kind, registers.readShort(eax))
      door(registers.readShort(eax)))
  open(showSquadAt, teamOpened, proc (number: int) = doors.openSquad(ClubId(number)))
  open(showPlayerAt, playerOpened, proc (number: int) = doors.openPlayer(PlayerId(number)))
  open(showCareerAt, managerOpened, proc (number: int) = doors.openManager(ManagerId(number)))

proc close*(days: WorldDays) = days.pages.close

proc save*(days: WorldDays; path: string) = days.pages.original.save(path)
  ## Keep the hosted game.

proc hosted*(days: WorldDays): Computer = days.pages.original.computer

proc screen*(days: WorldDays): Computer = days.pages.port.computer
  ## Where the world shows its pages.

proc newPhotoDoors*(days: WorldDays): Doors =
  ## Doors that lead nowhere yet, but the world's photos are behind its pages. The original never
  ## finds the photo of a cup whose name fills all of its place in the record, and does not show the
  ## ground behind the report of a match that somebody wants to read because of their players.
  const longestPhoto = 12
  let world = days.world
  func isLost(file: string): bool =
    file.len == longestPhoto and world.campaigns.items.anyIt(it.photo == file)
  proc isThere(file: string): bool =
    not file.isLost and days.screen.disk.findPath(file.encode).isSome
  let memory = days.screen.memory
  proc show(files: seq[string]) =
    let found = files.filterIt(it.isThere)
    if found.len > 0: memory.bringBack(KeptPhoto(found[0].encode))
  result = newDoors()
  result.showPhoto = show
  result.showOnPhoto = proc (files: seq[string]; page: ShowPage) =
    let before = memory.keepPhoto
    if days.world.current.match.showing != onlyReport: show(files)
    page()
    memory.bringBack(before)
  result.playOnPhoto = result.showOnPhoto

proc vary*(days: WorldDays; change: proc (memory: OriginalMemory)) =
  ## Change the same in both.
  for player in days.pages.players: change(player.computer.memory)
  days.world[] = days.hosted.readWorld[]

proc goTo*(days: WorldDays; day: int) =
  ## Go to another day of the same month.
  for player in days.pages.players: player.computer.memory.setDay(day)
  days.world.game.today.get.day = day
  days.world.game.weekday = days.world.game.today.get.weekday

proc sendGuestsAway*(days: WorldDays) =
  ## The original keeps those of a match that could not be held until the main menu opens.
  if days.pages.isAlone: return
  for club in days.hosted.memory.listClubsWithMadeUp: days.hosted.sendGuestsAway(club)

proc prepareNotes*(days: WorldDays) =
  ## Let the original find what it noted about players before their last match as it is now.
  if days.pages.isAlone: return
  let memory = days.hosted.memory
  for number in 0 ..< memory.countPlayers:
    let start = PlayerId(number).placeOf.address
    memory.writeBytes(start + keptNotesAt, memory.readBytes(start + notesAt, notesSize))

proc goTo*(days: WorldDays; date: Date) =
  for player in days.pages.players:
    player.computer.memory.setToday(date)
    player.computer.memory.setDay(date.day) # and the weekday
  days.world.game.today = some(date)
  days.world.game.weekday = date.weekday

proc begin(player: Player; work: proc () {.gcsafe.}) =
  let answer = new Answer
  player.answer = answer
  player.perform(proc () =
    work()
    answer[] = some(0'i32))

proc noteFirstLosers(days: WorldDays; hosted: World) =
  ## Until the first semi-finals ever the original remembers nobody who has lost a match.
  for name in [worldCup, europeanChampionship]:
    let id = hosted.game.famous[name]
    if days.hosted.memory.readLosers(id)[0] == ClubId(0):
      hosted.campaigns[id].losers = days.world.campaigns[id].losers

proc findDifference*(days: WorldDays): string =
  ## What is not the same in the two games now. The first is that of the hosted game.
  if days.pages.isAlone:
    days.world.settleReports
    days.world.putInOrder
    days.world.note
    return ""
  let hosted = days.hosted.readWorld
  let waitsForPlayer = hosted.plan.waitsForPlayer
  hosted.plan = days.world.plan # The original has most of it where no snapshot tells.
  hosted.plan.waitsForPlayer = waitsForPlayer
  shareExpected(hosted, days.world)
  days.noteFirstLosers(hosted)
  for world in [hosted, days.world]: world.putInOrder
  days.world.note
  findDifference(hosted, days.world)

proc compareWorlds*(days: WorldDays; where: string) =
  ## Fail if the games are not the same.
  let difference = days.findDifference
  if difference != "": raise newException(Mismatch, where & difference)

proc beginStep(days: WorldDays; where: string; hosted, own: proc () {.gcsafe.}): Answer =
  ## Let both do a step, up to where it waits or is over.
  let port = days.pages.port
  days.pages.act(where, proc (player: Player) =
    if player != port: player.begin(hosted)
    else:
      let start = getMonoTime()
      player.begin(own)
      days.timeInWorld += getMonoTime() - start)

proc comparePage*(days: WorldDays; where: string; listing: Address; own: proc () {.gcsafe.};
                  registers: seq[(Register, int)]; walk: proc (pages: Pair)) =
  ## Let both open a page, go through it, leave it, and compare the games.
  discard days.beginStep(where, proc () = discard days.hosted.call(listing, registers), own)
  walk(days.pages)
  let answer = days.pages.press(doneControl, where & ", leaving")
  if answer.isNone: raise newException(Mismatch, where & ": somebody is still there")
  days.compareWorlds(where)

proc walkStep*(days: WorldDays; where: string; hosted, own: proc () {.gcsafe.};
               walk: proc (pages: Pair)) =
  ## Let both do a step, with somebody who answers in their own way.
  if days.beginStep(where, hosted, own).isNone: walk(days.pages)

proc doStep*(days: WorldDays; where: string; hosted, own: proc () {.gcsafe.};
             seed = none(int)): int {.discardable.} =
  ## Let both do a step, and compare each page. News is read, and questions are answered in turn
  ## with yes and no, or if there is a seed, by chance. Returns how many pages there were, if they
  ## were not left to chance.
  var answer = days.beginStep(where, hosted, own)
  if answer.isNone and seed.isSome:
    days.pages.walkOn(seed.get, where, most = mostSteps)
    answer = days.pages.original.answer[]
  result = 0
  while answer.isNone and result < mostPages:
    inc result
    answer = days.pages.press((if days.pages.port.has(doneControl): doneControl else: result mod 2),
                              where & ", page " & $result)
  if answer.isNone: raise newException(Mismatch, where & ": too many pages")

proc compareStep*(days: WorldDays; where: string; hosted, own: proc () {.gcsafe.};
                  seed = none(int)): int {.discardable.} =
  ## Let both do a step, and compare the games too.
  result = days.doStep(where, hosted, own, seed)
  days.compareWorlds(where)

proc compareWalk*(days: WorldDays; where: string; listing: Address; own: proc () {.gcsafe.};
                  walk: proc (pages: Pair)) =
  ## The same with a routine of the hosted game, and somebody who answers in their own way.
  let computer = days.hosted
  days.walkStep(where, proc () = discard computer.call(listing, noRegisters), own, walk)
  days.compareWorlds(where)

proc compareStep*(days: WorldDays; where: string; listing: Address; own: proc () {.gcsafe.};
                  registers: seq[(Register, int)] = @[]; seed = none(int)): int {.discardable.} =
  ## The same with a routine of the hosted game.
  let computer = days.hosted
  days.compareStep(where, proc () = discard computer.call(listing, registers), own, seed)

# --- Beside ---
# Whole days of a world beside the same ones of the original alone, step by step. Nobody plays.

type Beside* = object
  ## Both of them, and who does what a day brings.
  days*: WorldDays
  own: WorldYear
  hosted: FootballYear

const
  holdMatchAt = 0x537B4'u32
  othersSteps = {newYearIsSaved, dayIsPlanned, menuOpens, menuCloses, seasonIsSaved,
                 longGameIsSaved, dayEnds} ## that ask a person or are done at once

proc prepare(days: WorldDays): Beside =
  ## Let the original do nothing but what a day needs, and give the world the same mistakes.
  days.hosted.keepHistories
  for listing in [printAt, showProgressAt]:
    days.hosted.standInFor(listing, proc (computer: Computer; registers: Registers): int32 = 0)
  # The port sends the guests of a match that could not be held home at once. Those of the next
  # matches would else get other numbers.
  days.hosted.addStep(holdMatchAt, proc (computer: Computer) = days.sendGuestsAway)
  Beside(days: days, own: newFaithfulYear(days.world, days.display, days.newPhotoDoors),
         hosted: days.hosted.newOriginalYear(days.hosted.newHostDisplay))

proc beginGame*(days: WorldDays): Beside =
  ## With the first day of a new game.
  result = days.prepare
  result.own.goOnAfterStart(isSavedGame = false)

proc goOnWithDays*(days: WorldDays): Beside =
  ## With the next day of a game that goes on.
  result = days.prepare
  let isFirst = days.world.game.today.get.isYearStart
  result.own.resume(if isFirst: newSeasonBegins else: competitionsGoOn)

proc playDay*(beside: Beside; seesSteps = false;
              compared: proc () = nil) =
  ## Do each step in both, until the next day begins. Once they turned out to be the same this day,
  ## `compared` is called.
  let days = beside.days
  let today = days.world.game.today.get
  days.prepareNotes
  while days.world.game.today.get == today:
    let step = beside.own.nextStep.get
    days.hosted.memory.write(waitsForPlayerAt, uint8(days.world.plan.waitsForPlayer))
    if step notin othersSteps:
      let routine = step.findRoutine(today)
      let where = $step & " on " & today.nameOf
      days.hosted.memory.withClearSpareRecord(isWanted = step == seasonEnds):
        days.doStep(where, proc () =
          discard days.hosted.call(routine.start, routine.registers)
          if step == matchesArePlayed: days.sendGuestsAway,
          proc () = beside.own.perform(step))
      if seesSteps or step == comparedAfter: days.compareWorlds(where)
      if step == comparedAfter and compared != nil: compared()
    beside.own.goOn(step)
  beside.hosted.turnPage(today)
  days.screen.memory.beginDay(today.dayAfter) # which its pages tell

# --- Match years ---
# The year of a world, put together so that its matches can be compared with those of the original.

proc newMatchYear*(world: World; display: Display; doors: Doors; kept = allBugs;
                   differsWhenWatched = false): WorldYear =
  ## With the comments on matches, and the pages of teams and players. Some bugs of the original can
  ## be `kept` in the matches.
  let teamPages = world.newTeamPages(display, doors, kept)
  doors.openSquad = proc (team: ClubId) = teamPages.showTeam(team)
  doors.openPlayer = proc (player: PlayerId) = teamPages.showPlayer(player)
  let lines = readFile(gameFolder / commentaryFile).readComments
  let host = teamPages.newMatchHost(lines, leavesTraces = differsWhenWatched)
  host.useOldSpeeds
  if differsWhenWatched: host.differWhenWatched
  newPeople(world, display, allBugs).newWorldYear(doors, host)

proc newMatchYear*(days: WorldDays; kept = allBugs;
                   differsWhenWatched = false): WorldYear =
  days.world.newMatchYear(days.display, days.newPhotoDoors, kept, differsWhenWatched)
