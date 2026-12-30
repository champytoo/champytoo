## Persons who lead teams in a world and play for weeks, beside the same in the original alone.
##
##     tools/bin/nim c -r tests/record/persons_beside.nim START SEED DAYS ERRANDS [OPTION...]
##
## START is `july` for the first days of a game with several managers, a month of a season like
## `1998-03`, at whose beginning three persons are appointed, or `new` for a new game of England,
## or `new:belgium+netherlands` for one with these leagues, which three persons join. The SEED
## decides on all that is clicked, and in the main menu somebody has ERRANDS each day at most: they
## buy and sell, talk about contracts, change tactics, resign, apply for jobs and go on holiday.
##
## After each click both have to show the same page, and after each day the games have to be the
## same. The program ends with the first difference, and leaves both pages in `work/beside/SEED`. At
## the end it tells what came of it.
##
## With `away=30` all go on holiday for two weeks after 30 days. With `only=lendOwn,exchangePlayers`
## nobody has other errands than these of `person_walks.nim`, and with `without=takeHoliday` never
## that one: whoever goes on holiday for that seldom comes back. With
## `lead=spain.2.5,England,Barcelona+Portugal` these are the teams of the persons: the fifth of the
## second division of Spain, a country, and a club and a country together. START can also be a day
## of a season with other leagues, like `france-italy-spain/1998-05`, or `again` for the game of the
## same SEED as it was kept last, which happens every ten days. A new game is recorded in
## `tests/recordings/persons`, and `tests/beside/tpersonrecordings.nim` plays it again without the
## original.

import std/[options, os, posix, sequtils, strutils, tables]
import helpers/[display_logs, led_years, new_worlds, person_recordings, person_walks, recordings,
                states, world_days]
import host/[addresses, computer]
import original_saves/original_memory
import play/days/football_year
import ui/pictures
import world/worlds except Player
from helpers/folders import gameFolder

const
  besideFolder = currentSourcePath.parentDir.parentDir.parentDir / "work" / "beside"
  usualTeams = @["Arsenal", "Chelsea", "Brentford"]
  daysAway = 14
  people = 3
  (lastGame, triedButtons) = ("last-game", "tried-buttons")
  daysUntilSave = 10
  lastSearch = 0x97F5A0'u32.listed ## The original keeps it for as long as the program runs.

func isNew(start: string): bool = start.startsWith("new")

func leaguesOf(start: string): set[Country] =
  ## `new` is a game of England, and `new:belgium+netherlands` one of these.
  result = {}
  if ':' notin start: return {england}
  for name in start.split(':')[1].split('+'): result.incl parseEnum[Country](name)

func folderOf(seed: int): string = besideFolder / $seed

proc begin(start: string; seed, errands: int; teams: seq[string]): LedYear =
  if start.isNew:
    let days = newWorldDays(NewGame(leagues: start.leaguesOf,
                                    luck: Random(state: uint32(seed))))
    for computer in [days.hosted, days.screen]: computer.memory.prepareCreated
    days.world.shareSpellings
    days.world.offerPlayers
    result = days.newLedYear(none(DayStep), seed, errands)
    result.awaitPeople(people)
    return
  let path = if start == "july": severalManagers.makePath
             elif start == "again": seed.folderOf / lastGame
             elif '/' in start: stateFolder / "seasons" / start
             else: seasonFolder / start
  let hasPersons = start in ["july", "again"]
  let beforehand = if hasPersons: nil else: restoreFrom(path, seasonOptions).readWorld
  let days = newWorldDays(path, proc (memory: OriginalMemory) =
    if start != "again": memory.prepareLed(seed)
    if not hasPersons: memory.appointAll(beforehand, teams))
  let next = if start == "july": menuOpens
             elif days.world.game.today.get.isYearStart: newSeasonBegins
             else: competitionsGoOn
  days.newLedYear(some(next), seed, errands)

func toErrands(words: string): seq[Errand] = words.split(',').mapIt(parseEnum[Errand](it))

proc plan(year: LedYear; options: seq[string]) =
  for option in options:
    let (name, value) = (option.split('=')[0], option.split('=')[1])
    case name
    of "away": year.planHoliday(parseInt(value), daysAway)
    of "lead": discard
    of "only": year.wish(value.toErrands)
    of "without": year.wish(Errand.toSeq.filterIt(it notin value.toErrands))
    else: raise newException(ValueError, "nobody knows what this means: " & option)

proc keep(year: LedYear; folder: string) =
  ## Keep all that is needed to go on from here.
  year.days.save(folder / lastGame)
  var lines: seq[string]
  for button, count in year.tried: lines.add button & "=" & $count
  writeFile(folder / triedButtons, lines.join("\n"))

proc recall(year: LedYear; folder: string) =
  for line in lines(folder / triedButtons):
    let parts = line.split('=')
    year.tried[parts[0]] = parseInt(parts[1])
  year.days.hosted.memory.write(lastSearch, 0'u8) # ChampyToo has none either

func findTeams(options: seq[string]): seq[string] =
  result = usualTeams
  for option in options:
    if option.startsWith("lead="): result = option.split('=')[1].split(',')

proc keepPages(days: WorldDays; folder: string) =
  for (name, computer) in [("hosted", days.hosted), ("own", days.screen)]:
    writeFile(folder / name & ".page", computer.memory.readBytes(pagePixelsAt, sizeof(Picture)))

proc tell(year: LedYear) =
  ## Say which messages there were, what came of it all, and which steps of a day never came.
  for title, count in year.days.display.titles: echo align($count, 5), "  ", title
  echo year.deeds.describe
  let never = toSeq(DayStep.low .. DayStep.high).filterIt(it notin year.steps + atOnce)
  echo "never: ", never.join(", ")

proc main() =
  discard alarm(0) # the limit on how long tests may take
  let (start, seed) = (paramStr(1), parseInt(paramStr(2)))
  let options = commandLineParams()[4 .. ^1]
  createDir(seed.folderOf)
  let year = begin(start, seed, errands = parseInt(paramStr(4)), options.findTeams)
  year.plan(options)
  if start == "again": year.recall(seed.folderOf)
  let world = year.days.world
  var recording = PersonRecording(slotName: year.slotName,
                                  marks: newRecording(start.leaguesOf, Random(state: uint32(seed)),
                                                      gameFolder))
  year.record
  var posts: Posts
  for number in 1 .. parseInt(paramStr(3)):
    let today = year.today
    for line in world.tellChanges(posts): echo "  ", line
    posts = world.listPosts
    try: year.playDay
    except CatchableError:
      year.days.keepPages(seed.folderOf)
      echo "clicked in this step: ", year.trail.join(" ")
      raise
    recording.marks.add(world)
    for line in world.tellMatches(today): echo "  ", line
    echo year.today.nameOf
    if number mod daysUntilSave == 0: year.keep(seed.folderOf)
  recording.events = year.days.display.log.events
  if start.isNew: recording.write(personFolder / $seed)
  year.tell
  year.close

main()
