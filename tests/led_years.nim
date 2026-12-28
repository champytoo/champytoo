## Persons who lead teams in a world, day after day and step after step, beside the same in the
## original alone. After each step they have to see the same pages, and after each day the games
## have to be the same.

import std/[options, os, strformat]
import host/[clock, computer, controls, live_calendar, manager_career_bridge,
             original_year_office, page_display, processor, slot_index, stand_ins]
import io/[comments_file, official_files]
import lucky_display, match_days, mended_slips, pairs, person_walks, states, world_days
import mode/football_year
import offices/[own_offices, own_year_office, team_pages]
import offices/doors
import original_saves/[guest_memory, layout, live_game, live_random]
import sim/[bugs, random]
import world/[game_store, saved_games]
import world/worlds except Player
from original_saves/sentences import commentaryFile
from mode/game_shelf import SlotNumber
from player import gameFolder, newFolder

type LedYear* = ref object
  days*: WorldDays
  steps*: set[DayStep] ## that have come up
  offices: OwnOffices
  hosted: YearOffice
  walk: PersonWalk

const
  waitsForPlayerAt = 0xA44961'u32.listed
  showProgressAt = 0x184E4'u32 ## a bar, which the world does not need
  (managerPages, playerPages, clubPages) = (1, 2, 3) ## in the original's counts of open pages
  atOnce = {dayIsPlanned, menuCloses, gameIsOver, dayEnds}

func nameOf*(date: Date): string = &"{date.year}-{date.month:02}-{date.day:02}"

proc openStore(days: WorldDays): GameStore =
  ## Where the world is saved: in a slot of its own with the same name.
  result = newGameStore(newFolder())
  result.open(openOfficial(gameFolder))
  let slot = SlotNumber(max(days.hosted.memory.readSlot, 1))
  result.slot = some(slot)
  result.name(slot, days.hosted.memory.readSlotName(slot))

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
  days.screen.standInFor(showCareerAt, proc (computer: Computer; registers: Registers): int32 =
    doors.openManager(ManagerId(registers.readShort(eax))))
  days.display.desk = offices.desk

proc newLedYear*(days: WorldDays; next: DayStep; seed, errands: int): LedYear =
  ## Begin with this step. The `seed` decides on all clicks, and somebody has so many `errands` in
  ## the main menu each day at most.
  days.hosted.mendSlips
  days.hosted.standInFor(showProgressAt, proc (computer: Computer; registers: Registers): int32 =
    0)
  for computer in [days.hosted, days.screen]: computer.clock.setStep(matchStep)
  let lines = openOfficial(gameFolder)(commentaryFile).readComments
  let offices = days.world.newOffices(days.display, days.newPhotoDoors, days.openStore, lines,
                                      kept = pageBugs)
  days.connect(offices)
  offices.year.resume(next)
  LedYear(days: days, offices: offices, walk: days.newPersonWalk(seed, errands),
          hosted: days.hosted.newYearOffice(days.hosted.newHostDisplay))

proc prepareLed*(memory: GuestMemory; luck: int) =
  memory.write(leaveAloneAt, 1'u8)
  memory.lengthenDash
  memory.shareFamilyNames
  memory.writeRandom(Random(state: uint32(luck)))

proc doStep(year: LedYear; step: DayStep; where: string) =
  ## Let both do it with the same clicks.
  let (days, offices, walk) = (year.days, year.offices, year.walk)
  let (start, registers) = step.findRoutine(days.world.game.today.get)
  var answer = new int32
  walk.beginStep
  days.walkStep(where, proc () =
    answer[] = days.hosted.call(start, registers)
    if step == matchesArePlayed: days.sendGuestsAway,
    proc () = offices.perform(step), proc (pages: Pair) = walk.walkOn(pages, step, where))
  if step == squadsAreChecked and
      ((answer[] and 0xFF) != 0) != offices.year.hasEverybodyNamedSquads:
    raise newException(Mismatch, where & ": only one lets the days go by")

proc playDay*(year: LedYear; seesSteps = false) =
  ## Do each step in both, until the next day begins. With `seesSteps` the games are compared after
  ## each of them.
  let (days, office) = (year.days, year.offices.year)
  let today = days.world.game.today.get
  days.prepareNotes
  year.walk.beginDay(days.world.game.daysPlayed)
  while days.world.game.today.get == today:
    let step = office.nextStep.get
    let where = $step & " on " & today.nameOf
    days.hosted.memory.write(waitsForPlayerAt, uint8(days.world.plan.waitsForPlayer))
    if step == seasonEnds: days.hosted.memory.clearSpareRecord
    if step notin atOnce: year.doStep(step, where)
    year.steps.incl step
    if seesSteps: days.compareWorlds(where)
    office.goOn(step)
  year.hosted.turnPage(today)
  days.screen.memory.beginDay(today.dayAfter) # which its pages tell
  days.compareWorlds("the end of " & today.nameOf)

proc today*(year: LedYear): Date = year.days.world.game.today.get

func trail*(year: LedYear): seq[string] = year.walk.trail
  ## What was done in the last step.

proc keep*(year: LedYear; folder: string) =
  ## Store both games, to go on with them another time.
  createDir(folder)
  let path = folder / year.today.nameOf
  year.days.save(path)
  year.days.world.save("led", path & ".save")

proc close*(year: LedYear) = year.days.close
