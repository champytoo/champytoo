## Whole seasons of a world that nobody plays in, without the original.
##
##     tools/bin/nim c -r tests/world_seasons.nim [LEAGUES [SEASONS [SEED]]]
##
## The leagues are like `england-scotland`, and the first game is a new one. At the start of each
## month the world has to hang together, and is kept in `work/world`, from where the next run goes
## on. To play some months again, delete these files. For each month it tells how long its days
## took, and for each season who won what.

import std/[algorithm, options, os, sequtils, strformat, strutils, times]
import io/[game_files, official_files]
import mode/football_year
import offices/[doors, own_people, own_year_office]
import sim/manager_tables
import ui/game_fonts
import world/[creation, saved_games, soundness]
import quiet_display
from folders import gameFolder

type Timing = seq[float] ## of days, in thousandths of a second

const
  worldFolder = currentSourcePath.parentDir.parentDir / "work" / "world"
  milliseconds = 1000
  (firstYear, lastMonth) = (1997, 7)
  (leastTeams, topTeams) = (8, 3) ## of a table that is worth to print

func share(timing: Timing; part: float): float =
  ## The time that so great a part of the days does not take longer than.
  let sorted = timing.sorted
  sorted[int(part * float(sorted.high))]

func nameOfMonth(world: World): string =
  let today = world.game.today.get
  &"{today.year}-{today.month:02}"

proc playDay(office: OwnYearOffice; world: World) =
  ## Do all steps until the page of the calendar is turned.
  let day = world.game.today
  while world.game.today == day:
    let step = office.nextStep.get
    try: office.perform(step)
    except UnfinishedStep: discard # menus and saves
    office.goOn(step)

proc playMonth(office: OwnYearOffice; world: World): Timing =
  ## Play until the first day of the next one.
  let month = world.game.today.get.month
  result = @[]
  while world.game.today.get.month == month:
    let start = cpuTime()
    office.playDay(world)
    result.add (cpuTime() - start) * milliseconds
  let fault = world.findFault
  doAssert fault == "", "on " & $world.game.today.get & fault

func describeTables(world: World): string =
  ## The best teams of each league, and how much of its season is over.
  result = ""
  for id, competition in world.game.competitions:
    let campaign {.cursor.} = world.campaigns[id]
    for table in campaign.tables:
      if table.lines.len < leastTeams: continue
      let best = table.lines[0 ..< topTeams].mapIt(
        &"{world.game.clubs[it.club].shortName} {it.points}")
      let played = table.lines.mapIt(it.played)
      result.add &"\n  {competition.name}: {best.join(\", \")}; " &
                 &"{played.min} to {played.max} of {table.matches} matches"

func describeFinals(world: World): string =
  ## Who won the cups of this season.
  result = ""
  for id, competition in world.game.competitions:
    for final in world.campaigns[id].finals:
      if final.year > world.game.season and final.winner.isSome:
        result.add &"\n  {competition.name}: {world.game.clubs[final.winner.get].shortName}"

proc begin(folder: string; leagues: set[Country]; seed: uint32): World =
  ## Go on with the latest month that there is, or with a new game.
  let saved = toSeq(walkFiles(folder / "*.save")).sorted
  if saved.len > 0: restore(saved[^1])
  else: create(NewWorld(leagues: leagues, random: Random(state: seed),
                        readOfficial: openOfficial(gameFolder)))

proc beginDay(office: OwnYearOffice; world: World) =
  ## A month is kept before the first step of its first day.
  if world.game.daysPlayed == 0: office.goOnAfterStart(isSavedGame = false)
  else: office.resume(if world.game.today.get.isYearStart: newSeasonBegins else: competitionsGoOn)

proc main() =
  let names = if paramCount() > 0: paramStr(1) else: $england
  let years = if paramCount() > 1: parseInt(paramStr(2)) else: 1
  let seed = if paramCount() > 2: parseInt(paramStr(3)) else: 1997
  var leagues: set[Country]
  for name in names.split('-'): leagues.incl parseEnum[Country](name)
  let folder = worldFolder / names & "-" & $seed
  createDir(folder)
  let world = begin(folder, leagues, uint32(seed))
  let display = newQuietDisplay(openGameFiles(gameFolder).readGameFonts.measure)
  let doors = newDoors()
  doors.enterHallOfFame = proc (people: seq[BestManager]) = discard # nobody plays
  let office = newPeople(world, display).newYearOffice(doors)
  office.beginDay(world)
  while world.game.today.get.year < firstYear + years or world.game.today.get.month < lastMonth:
    let name = world.nameOfMonth
    let timing = office.playMonth(world)
    echo &"{name}: usually {timing.share(0.5):.1f} ms a day, 90% at most ",
         &"{timing.share(0.9):.1f}, the longest {timing.max:.1f}"
    if world.game.today.get.month == lastMonth - 1:
      echo world.describeTables, world.describeFinals
    world.save(names, folder / world.nameOfMonth & ".save")

main()
