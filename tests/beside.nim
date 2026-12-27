## Whole days of a world beside the same ones of the original alone, step by step. Nobody plays.

import std/[options, strformat]
import leagues, world_days
import host/[computer, guest_memory, history_files, layout, live_calendar, original_year_office,
             page_display, processor, stand_ins]
import mode/football_year
import offices/[doors, own_backstage, own_match_day, own_people, own_year_office]
import sim/contests except Player
import sim/manager_tables
import world/worlds except Player

type Beside* = object
  ## Both of them, and who does what a day brings.
  days*: WorldDays
  own: OwnYearOffice
  hosted: YearOffice

const
  showProgressAt = 0x184E4'u32
  waitsForPlayerAt = 0xA44961'u32.listed
  othersSteps = {newYearIsSaved, dayIsPlanned, menuOpens, menuCloses, seasonIsSaved,
                 longGameIsSaved, gameIsOver, dayEnds} ## that ask a person or are done at once

proc prepare(days: WorldDays): Beside =
  ## Let the original do nothing but what a day needs, and give the world the same mistakes.
  days.hosted.silencePrinting
  days.hosted.keepHistories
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

proc beginGame*(days: WorldDays): Beside =
  ## With the first day of a new game.
  result = days.prepare
  result.own.goOnAfterStart(isSavedGame = false)

proc goOnWithDays*(days: WorldDays): Beside =
  ## With the next day of a game that goes on.
  result = days.prepare
  let isFirst = days.world.game.today.get.isYearStart
  result.own.resume(if isFirst: newSeasonBegins else: competitionsGoOn)

func nameOf*(date: Date): string = &"{date.year}-{date.month:02}-{date.day:02}"

proc playDay*(beside: Beside; seesSteps: bool) =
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
