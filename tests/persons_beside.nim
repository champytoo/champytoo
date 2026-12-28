## Persons who lead teams in a world and play for weeks, beside the same in the original alone.
##
##     tools/bin/nim c -r tests/persons_beside.nim START SEED DAYS ERRANDS [away=DAYS] [only=...]
##
## START is `july` for the first days of a game with several managers, a month of a season like
## `1998-03`, at whose beginning three persons are appointed, or `new` for a new game of England,
## which three persons join. The SEED decides on all that is clicked, and in the main menu somebody
## has ERRANDS each day at most: they buy and sell, talk about contracts, change tactics, resign,
## apply for jobs and go on holiday. After each click both have to show the same page, and after
## each day the games have to be the same. The program ends with the first difference, and leaves
## both pages in `work/beside`. At the end it tells what came of it.
##
## With `away=30` all go on holiday for two weeks after 30 days. With `only=lendOwn,exchangePlayers`
## nobody has other errands than these of `tests/errands.nim`. A new game is recorded in
## `tests/recordings/persons`: `tests/tpersonrecordings.nim` plays it again without the original.

import std/[options, os, posix, sequtils, strutils, tables]
import created_days, deeds, display_logs, errands, led_years, lucky_display, pairs
import person_recordings, recordings, states, walks, world_days
import host/computer
import mode/football_year
import original_saves/original_memory
import ui/pictures
import world/worlds except Player
from player import gameFolder

const
  besideFolder = currentSourcePath.parentDir.parentDir / "work" / "beside"
  brentford = ClubId(607)
  daysAway = 14
  people = 3

proc begin(start: string; seed, errands: int): LedYear =
  if start == "new":
    let days = createDays({england}, some(Random(state: uint32(seed))))
    for computer in [days.hosted, days.screen]: computer.memory.prepareCreated
    days.world.shareSpellings
    days.world.offerPlayers
    result = days.newLedYear(none(DayStep), seed, errands)
    result.awaitPeople(people)
    return
  let days = newWorldDays(if start == "july": severalManagers.makePath else: seasonFolder / start,
    proc (memory: OriginalMemory) =
      memory.prepareLed(seed)
      if start != "july":
        for person, team in [arsenal, chelsea, brentford]: memory.appoint(team, person))
  let next = if start == "july": menuOpens
             elif days.world.game.today.get.isYearStart: newSeasonBegins
             else: competitionsGoOn
  days.newLedYear(some(next), seed, errands)

proc plan(year: LedYear; options: seq[string]) =
  for option in options:
    let (name, value) = (option.split('=')[0], option.split('=')[1])
    case name
    of "away": year.planHoliday(parseInt(value), daysAway)
    of "only": year.wish(value.split(',').mapIt(parseEnum[Errand](it)))
    else: raise newException(ValueError, "nobody knows what this means: " & option)

proc keepPages(days: WorldDays) =
  createDir(besideFolder)
  for (name, computer) in [("hosted", days.hosted), ("own", days.screen)]:
    writeFile(besideFolder / name & ".page", computer.memory.readBytes(pageAt, sizeof(Picture)))

proc tell(year: LedYear) =
  ## Say which messages there were, what came of it all, and which steps of a day never came.
  for title, count in year.days.display.titles: echo align($count, 5), "  ", title
  echo year.deeds.describe
  let never = toSeq(DayStep.low .. DayStep.high).filterIt(it notin year.steps + atOnce)
  echo "never: ", never.join(", ")

proc main() =
  discard alarm(0) # the limit on how long tests may take
  let (start, seed) = (paramStr(1), parseInt(paramStr(2)))
  let year = begin(start, seed, errands = parseInt(paramStr(4)))
  year.plan(commandLineParams()[4 .. ^1])
  let world = year.days.world
  var recording = PersonRecording(slotName: year.slotName,
                                  marks: newRecording({england}, Random(state: uint32(seed)),
                                                      gameFolder))
  year.record
  for number in 1 .. parseInt(paramStr(3)):
    try: year.playDay
    except CatchableError:
      year.days.keepPages
      echo "clicked in this step: ", year.trail.join(" ")
      raise
    recording.marks.add(world)
    echo year.today.nameOf
  recording.events = year.days.display.log.events
  if start == "new": recording.write(personFolder / $seed)
  year.tell
  year.close

main()
