## Whole days of a world beside the same ones of the original alone, step by step. Nobody plays.

import std/options
import lone_days, spare_record, world_days
import host/[computer, history_files, live_calendar, original_year_office, page_display, processor,
             stand_ins]
import mode/football_year
import offices/own_year_office
import original_saves/[addresses, original_memory]
import world/worlds except Player

type Beside* = object
  ## Both of them, and who does what a day brings.
  days*: WorldDays
  own: OwnYearOffice
  hosted: YearOffice

const
  showProgressAt = 0x184E4'u32
  printAt = 0xBE168'u32 ## notes for its makers, where nobody can see them
  holdMatchAt = 0x537B4'u32
  waitsForPlayerAt = 0xA44961'u32.listed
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
  Beside(days: days, own: newOldOffice(days.world, days.display, days.newPhotoDoors),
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
