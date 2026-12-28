## Seasons long after those that the original plays, which ended in 2026.

import std/[options, os, sequtils]
import mode/football_year
import offices/[doors, own_people, own_year_office]
import io/game_files
import sim/[manager_tables, tournaments]
import ui/game_fonts
import world/[saved_games, soundness, worlds]
import differences, moved_years, own_games, quiet_display, states, suites
from player import gameFolder

const
  later = 32 ## years, a multiple of four: the World Cups are played in even years as before

proc playMonth(office: OwnYearOffice; world: World) =
  ## Go on until the first day of the next month, and see whether the world still hangs together.
  let month = world.game.today.get.month
  while world.game.today.get.month == month:
    let step = office.nextStep.get
    try: office.perform(step)
    except UnfinishedStep: discard # the main menu, and saving the game
    office.goOn(step)
  let fault = world.findFault
  doAssert fault == "", "on " & $world.game.today.get & fault

func listWinners(world: World; year: int): seq[FamousCompetition] =
  ## The famous competitions that somebody has won in a year.
  result = @[]
  for name, id in world.game.famous:
    if world.campaigns[id].finals.anyIt(it.year == year and it.winner.isSome): result.add name

suite "a season after 2026":
  test "is played to its end, and the next one begins":
    let summer = seasonFolder / "1998-07"
    if not fileExists(summer): skip()
    else:
      let world = restoreFrom(summer).readWorld
      world.moveBy(later)
      let first = world.game.today.get.year
      let display = newQuietDisplay(openGameFiles(gameFolder).readGameFonts.measure)
      let doors = newDoors()
      doors.enterHallOfFame = proc (people: seq[BestManager]) = discard # nobody plays
      let office = newPeople(world, display).newYearOffice(doors)
      office.goOnAfterStart(isSavedGame = false)
      while world.game.season <= first: office.playMonth(world)
      check world.game.season == first + 1
      let winners = world.listWinners(first + 1)
      for name in [englishPremier, faCup, championsLeague, uefaCup]: check name in winners
      check findDifference(readSavedGame(world.toSavedGame("later"))[], world[]) == ""

suite "tournaments after 2026":
  test "are held by the countries of the original's list, and then by the first ones again":
    check hostOf(2002, isWorldCup = true) == "Japan"
    check hostOf(2026, isWorldCup = true) == "Mexico"
    check hostOf(2030, isWorldCup = true) == "Japan"
    check hostOf(2024, isWorldCup = false) == "Portugal"
    check hostOf(2028, isWorldCup = false) == "Italy"
