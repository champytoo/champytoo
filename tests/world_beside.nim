## A game that a world has created and plays alone, beside the same one in the hosted game.
##
##     tools/bin/nim c -r tests/world_beside.nim LEAGUES [DAYS]     # like england-scotland 31
##     tools/bin/nim c -r tests/world_beside.nim LEAGUES 31 steps   # to find what differs in a day
##
## Nobody plays, and both begin with the same luck. After each day they have to be the same, or even
## after each of its steps, and the program ends with the first difference. It keeps both at the
## start of each month, or each day with `steps`, in `work/beside`, and goes on with the latest one
## the next time.

import std/[algorithm, options, os, sequtils, strformat, strutils]
import created_days, pairs, world_days
import host/[computer, guest_memory, layout, live_calendar, original_year_office, page_display,
             processor, stand_ins]
import mode/football_year
import offices/[doors, own_backstage, own_match_day, own_people, own_year_office]
import sim/contests except Player
import sim/manager_tables
import ui/pictures
import world/saved_games
import world/worlds except Player

type Beside = object
  ## Both of them, and who does what a day brings.
  days: WorldDays
  own: OwnYearOffice
  hosted: YearOffice

const
  besideFolder = currentSourcePath.parentDir.parentDir / "work" / "beside"
  showProgressAt = 0x184E4'u32
  waitsForPlayerAt = 0xA44961'u32.listed
  othersSteps = {newYearIsSaved, dayIsPlanned, menuOpens, menuCloses, seasonIsSaved,
                 longGameIsSaved, gameIsOver, dayEnds} ## that ask a person or are done at once

proc prepare(days: WorldDays): Beside =
  days.prepareMatches
  days.hosted.standInFor(showProgressAt, proc (computer: Computer; registers: Registers): int32 =
    0)
  let (world, display, doors) = (days.world, days.display, days.newPhotoDoors)
  doors.enterHallOfFame = proc (people: seq[BestManager]) = discard # nobody plays
  let backstage = world.newBackstage(display, doors)
  backstage.mistakes = {low(OldMistake) .. high(OldMistake)}
  let day = world.newMatchDay(display, backstage, doors, mistakes = backstage.mistakes,
                              callsLateCupTied = true)
  let people = newPeople(world, display, {low(YearMistake) .. high(YearMistake)})
  Beside(days: days, own: people.newYearOffice(doors, day),
         hosted: days.hosted.newYearOffice(days.hosted.newHostDisplay))

func nameOf(date: Date): string = &"{date.year}-{date.month:02}-{date.day:02}"

proc playDay(beside: Beside; seesSteps: bool) =
  ## Do each step in both, until the next day begins.
  let days = beside.days
  let today = days.world.game.today.get
  days.prepareNotes
  while days.world.game.today.get == today:
    let step = beside.own.nextStep.get
    days.hosted.memory.write(waitsForPlayerAt, uint8(days.world.plan.waitsForPlayer))
    if step notin othersSteps:
      let routine = step.findRoutine(today)
      let where = $step & " on " & today.nameOf
      if step == seasonEnds: days.hosted.memory.clearSpareRecord
      days.doStep(where, proc () =
        discard days.hosted.call(routine.start, routine.registers)
        if step == matchesArePlayed: days.sendGuestsAway,
        proc () = beside.own.perform(step))
      if seesSteps or step == talksGoOn: days.compareWorlds(where)
    beside.own.goOn(step)
  beside.hosted.turnPage(today)
  days.screen.memory.beginDay(today.dayAfter) # which its pages tell

proc keepPages(days: WorldDays; folder: string) =
  ## Store what each of them shows, a byte for each point, to see what differs.
  for (name, computer) in [("hosted", days.hosted), ("own", days.screen)]:
    writeFile(folder / name & ".page", computer.memory.readBytes(pageAt, sizeof(Picture)))

proc keep(days: WorldDays; folder: string) =
  let path = folder / days.world.game.today.get.nameOf
  days.save(path)
  days.world.save("beside", path & ".save")

proc begin(folder: string; leagues: set[Country]): Beside =
  let saved = toSeq(walkFiles(folder / "*.save")).sorted
  if saved.len == 0:
    result = createDays(leagues).prepare
    result.own.goOnAfterStart(isSavedGame = false)
    return
  result = newWorldDays(saved[^1].changeFileExt(""), created = restore(saved[^1])).prepare
  let isFirst = result.days.world.game.today.get.isYearStart
  result.own.resume(if isFirst: newSeasonBegins else: competitionsGoOn)

proc main() =
  let folder = besideFolder / paramStr(1)
  createDir(folder)
  var leagues: set[Country]
  for name in paramStr(1).split('-'): leagues.incl parseEnum[Country](name)
  let beside = begin(folder, leagues)
  let seesSteps = paramCount() > 2
  for number in 1 .. (if paramCount() > 1: parseInt(paramStr(2)) else: 31):
    try: beside.playDay(seesSteps)
    except Mismatch:
      beside.days.keepPages(folder)
      raise
    let today = beside.days.world.game.today.get
    echo today.nameOf
    if seesSteps or today.day == 1: beside.days.keep(folder)
  beside.days.close

main()
