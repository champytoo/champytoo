## Seasons long after those that the original plays, which ended in 2026.
##
## Needs nothing of the original.

import std/[options, sequtils]
import play/days/[football_year, world_year]
import sim/countries/tournaments
import world/[saved_games, soundness]
import differences, invented_worlds, moved_years, suites

const
  lastMonth = Date(year: 1998, month: 7, day: 1)
  later = 32 ## years, a multiple of four: the World Cups are played in even years as before

proc playMonth(year: WorldYear; world: World) =
  ## Go on until the first day of the next month, and see whether the world still hangs together.
  let month = world.game.today.get.month
  while world.game.today.get.month == month:
    let step = year.nextStep.get
    try: year.perform(step)
    except UnfinishedStep: discard # the main menu, and saving the game
    year.goOn(step)
  let fault = world.findFault
  doAssert fault == "", "on " & $world.game.today.get & fault

func listWinners(world: World; year: int): seq[FamousCompetition] =
  ## The famous competitions that somebody has won in a year.
  result = @[]
  for name, id in world.game.famous:
    if world.campaigns[id].finals.anyIt(it.year == year and it.winner.isSome): result.add name

suite "a season after 2026":
  test "is played to its end, and the next one begins":
    let world = newWorldOn(lastMonth)
    world.moveBy(later)
    let year = world.newYear
    year.goOnAfterStart(isSavedGame = true)
    let first = world.game.today.get.year
    while world.game.season <= first: year.playMonth(world)
    check world.game.season == first + 1
    let winners = world.listWinners(first + 1)
    for name in [englishPremier, faCup, championsLeague, uefaCup]: check name in winners
    check findDifference(readSavedGame(world.toSavedGame("later"))[], world[]) == ""
