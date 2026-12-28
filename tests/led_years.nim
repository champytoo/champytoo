## Persons who lead teams in a world, day after day and step after step, beside the same in the
## original alone. After each step they have to see the same pages, and after each day the games
## have to be the same.

import std/[options, strformat, tables]
import host/[clock, computer, controls, live_calendar, live_game, live_random,
             original_year_office, page_display, processor, slot_index,
             stand_ins]
import io/[comments_file, official_files]
import deeds, display_logs, errands, lucky_display, match_days, mended_slips, pairs,
       person_recordings, person_walks, spare_record, states, world_days
import mode/football_year
import offices/[own_offices, own_year_office, team_pages]
import offices/doors
import original_saves/[addresses, original_memory]
import sim/[bugs, random]
import world/game_store
import world/worlds except Player
from io/official_files import commentaryFile
from mode/game_shelf import SlotNumber
from player import gameFolder

type LedYear* = ref object
  days*: WorldDays
  steps*: set[DayStep] ## that have come up
  deeds*: Deeds ## of the persons
  offices: OwnOffices
  hosted: YearOffice
  walk: PersonWalk

const
  waitsForPlayerAt = 0xA44961'u32.listed
  minuteBegins = 0x5446B'u32 ## of a match, where the original looks at the clock
  showProgressAt = 0x184E4'u32 ## a bar, which the world does not need
  (managerPages, playerPages, clubPages) = (1, 2, 3) ## in the original's counts of open pages
  atOnce* = {dayIsPlanned, menuCloses, dayEnds} ## steps that need no page

func nameOf*(date: Date): string = &"{date.year}-{date.month:02}-{date.day:02}"

proc openStore(days: WorldDays): GameStore =
  ## Where the world is saved: in a slot of its own with the same name.
  let slot = SlotNumber(max(days.hosted.memory.readSlot, 1))
  openStore(slot, days.hosted.memory.readSlotName(slot), gameFolder)

proc whileOpen(screen: Computer; kind: int; showPage: proc () {.gcsafe.}) =
  ## Count a page of this kind until it is left: from the second on no names lead to another one.
  proc count(change: int) =
    var counts = screen.memory.readPageCounts
    counts[kind] = uint8(int(counts[kind]) + change)
    screen.memory.writePageCounts(counts)
  count(1)
  showPage()
  count(-1)

proc connect(days: WorldDays; offices: OwnOffices) =
  ## Let the names on the world's pages lead to its own pages.
  let doors {.cursor.} = offices.doors
  let backstage {.cursor.} = offices.backstage
  let screen {.cursor.} = days.screen
  doors.openSquad = proc (team: ClubId) =
    screen.whileOpen(clubPages, proc () = backstage.showTeam(team))
  doors.openPlayer = proc (player: PlayerId) =
    screen.whileOpen(playerPages, proc () = backstage.showPlayer(player, pageBugs))
  doors.openManager = proc (manager: ManagerId) =
    screen.whileOpen(managerPages, proc () = backstage.showManager(manager, pageBugs))
  doors.openReport = proc (report: MatchReport) = backstage.showReport(report)
  days.openBy(doors)
  days.display.desk = offices.desk

proc newLedYear*(days: WorldDays; next: Option[DayStep]; seed, errands: int): LedYear =
  ## Begin with this step, or with a new game. The `seed` decides on all clicks, and somebody has so
  ## many `errands` in the main menu each day at most.
  days.hosted.mendSlips
  days.hosted.standInFor(showProgressAt, proc (computer: Computer; registers: Registers): int32 =
    0)
  for computer in [days.hosted, days.screen]: computer.clock.setStep(matchStep)
  days.hosted.onReaching(minuteBegins, proc (computer: Computer) = computer.clock.turnBack)
  days.display.turnsBackClock = true
  let lines = openOfficial(gameFolder)(commentaryFile).readComments
  let offices = days.world.newOffices(days.display, days.newPhotoDoors, days.openStore, lines,
                                      kept = pageBugs)
  offices.backstage.ignoresShirtClicks = true
  offices.front.hasChoices = false
  days.connect(offices)
  if next.isSome: offices.year.resume(next.get)
  else: offices.year.goOnAfterStart(isSavedGame = false)
  LedYear(days: days, offices: offices, walk: days.newPersonWalk(seed, errands),
          hosted: days.hosted.newYearOffice(days.hosted.newHostDisplay))

proc prepareLed*(memory: OriginalMemory; luck: int) =
  memory.write(leaveAloneAt, 1'u8)
  memory.lengthenDash
  memory.shareFamilyNames
  memory.writeRandom(Random(state: uint32(luck)))

proc prepareCreated*(memory: OriginalMemory) =
  ## The same for a new game, whose luck and names are the world's already. See `offerOf`.
  memory.write(leaveAloneAt, 1'u8)
  memory.lengthenDash
  memory.shareFamilyNames
  for id, player in memory.readGame.players:
    var offered = player
    offered.transferStatus = id.offerOf(player)
    memory.writePlayer(id, offered)

proc doStep(year: LedYear; step: DayStep; where: string) =
  ## Let both do it with the same clicks.
  let (days, offices, walk) = (year.days, year.offices, year.walk)
  let (start, registers) = step.findRoutine(days.world.game.today.get)
  var answer = new int32
  walk.beginStep
  let before = days.world.look
  days.walkStep(where, proc () =
    answer[] = days.hosted.call(start, registers)
    if step == matchesArePlayed: days.sendGuestsAway,
    proc () = offices.perform(step), proc (pages: Pair) = walk.walkOn(pages, step, where))
  if step == menuOpens: year.deeds.noteFriendlies(days.world, before)
  year.deeds.note(days.world, before)
  if step == squadsAreChecked and
      ((answer[] and 0xFF) != 0) != offices.year.hasEverybodyNamedSquads:
    raise newException(Mismatch, where & ": only one lets the days go by")

proc playDay*(year: LedYear; seesSteps = false) =
  ## Do each step in both, until the next day begins. With `seesSteps` the games are compared after
  ## each of them.
  let (days, office) = (year.days, year.offices.year)
  let today = days.world.game.today.get
  days.prepareNotes
  for computer in [days.hosted, days.screen]: computer.clock.turnBack
  year.walk.beginDay(days.world.game.daysPlayed)
  while days.world.game.today.get == today:
    let step = office.nextStep.get
    let where = $step & " on " & today.nameOf
    days.hosted.memory.write(waitsForPlayerAt, uint8(days.world.plan.waitsForPlayer))
    days.hosted.memory.withClearSpareRecord(isWanted = step == seasonEnds):
      if step notin atOnce: year.doStep(step, where)
    year.steps.incl step
    if seesSteps: days.compareWorlds(where)
    office.goOn(step)
  year.deeds.noteDay(days.world)
  year.hosted.turnPage(today)
  days.screen.memory.beginDay(today.dayAfter) # which its pages tell
  days.compareWorlds("the end of " & today.nameOf)

proc today*(year: LedYear): Date = year.days.world.game.today.get

proc awaitPeople*(year: LedYear; count: int) = year.walk.people = count
  ## Let so many join before the days go by.

proc slotName*(year: LedYear): string = year.days.hosted.memory.readSlotName(SlotNumber(1))

proc tried*(year: LedYear): var CountTable[string] = year.walk.tried
  ## How often each button was clicked.

proc wish*(year: LedYear; errands: seq[Errand]) = year.walk.wishes = errands
  ## Let the persons have only these errands.

proc planHoliday*(year: LedYear; start, days: int) =
  ## Let all persons be away for so many days, after `start` more days.
  let first = year.days.world.game.daysPlayed + start
  year.walk.holiday = first ..< first + days

func trail*(year: LedYear): seq[string] = year.walk.trail
  ## What was done in the last step.

proc record*(year: LedYear) = year.days.display.log = DisplayLog()
  ## Write down all that is done from now on.

proc close*(year: LedYear) = year.days.close
