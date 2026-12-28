## Persons who lead teams in a world and play for weeks, beside the same in the original alone.
##
##     tools/bin/nim c -r tests/persons_beside.nim START SEED DAYS ERRANDS
##
## START is `july` for the first days of a game with several managers, or a month of a season, like
## `1998-03`, at whose beginning three persons are appointed. The SEED decides on all that is
## clicked, and in the main menu somebody has ERRANDS each day at most: they buy and sell, talk
## about contracts, change tactics, resign, apply for jobs and go on holiday. After each click both
## have to show the same page, and after each day the games have to be the same. The program ends
## with the first difference, and leaves both pages in `work/beside`. At the end it tells what has
## come up.

import std/[options, os, sequtils, strutils, tables]
import led_years, lucky_display, pairs, states, walks, world_days
import host/computer
import mode/football_year
import original_saves/original_memory
import ui/pictures
import world/worlds except Player

const
  besideFolder = currentSourcePath.parentDir.parentDir / "work" / "beside"
  brentford = ClubId(607)

proc begin(start: string; seed, errands: int): LedYear =
  let days = newWorldDays(if start == "july": severalManagers.makePath else: seasonFolder / start,
    proc (memory: OriginalMemory) =
      memory.prepareLed(seed)
      if start != "july":
        for person, team in [arsenal, chelsea, brentford]: memory.appoint(team, person))
  let next = if start == "july": menuOpens
             elif days.world.game.today.get.isYearStart: newSeasonBegins
             else: competitionsGoOn
  days.newLedYear(next, seed, errands)

proc keepPages(days: WorldDays) =
  createDir(besideFolder)
  for (name, computer) in [("hosted", days.hosted), ("own", days.screen)]:
    writeFile(besideFolder / name & ".page", computer.memory.readBytes(pageAt, sizeof(Picture)))

proc tell(year: LedYear) =
  ## Say which messages there were, and which steps of a day never came.
  for title, count in year.days.display.titles: echo align($count, 5), "  ", title
  echo "never: ", toSeq(DayStep.low .. DayStep.high).filterIt(it notin year.steps).join(", ")

proc main() =
  let (seed, days, errands) = (parseInt(paramStr(2)), parseInt(paramStr(3)), parseInt(paramStr(4)))
  let year = begin(paramStr(1), seed, errands)
  for number in 1 .. days:
    try: year.playDay
    except CatchableError:
      year.days.keepPages
      echo "clicked in this step: ", year.trail.join(" ")
      raise
    echo year.today.nameOf
  year.tell
  year.close

main()
