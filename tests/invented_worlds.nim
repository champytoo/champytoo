## Worlds of the invented game that tests begin with. The port makes them alone, so these tests need
## nothing of the original.

import std/[options, sequtils, strutils]
import io/official_files
import play/doors
import play/days/[everybody, football_year, world_year]
import sim/managers/[manager_tables, new_managers]
import ui/game_fonts
import world/[creation, jobs, worlds]
import invented_files, quiet_display
export creation, inventedFolder, worlds

const
  usualLuck = Random(state: 1997)
  names = ["Ada Lovelace", "Charles Babbage", "Grace Hopper"]

proc newInventedWorld*(leagues = {england}; luck = usualLuck; kept: set[Bug] = {}): World =
  ## A new game, before its first day.
  create(NewWorld(leagues: leagues, random: luck, readOfficial: openOfficial(inventedFolder),
                  kept: kept))

func clubsOf*(world: World; division: FamousCompetition): seq[ClubId] =
  ## The clubs of a league.
  let id = world.game.famous[division]
  world.game.clubs.ids.toSeq.filterIt(world.game.clubs[it].division == some(id))

proc letJoin*(world: World; team: ClubId; name = names[0]) =
  ## Let one more person lead a team.
  let words = name.split(' ')
  world.join(team, world.game.newManager(team, words[0], words[1]), News())

proc newYear*(world: World): WorldYear =
  ## The days of a world, of which nobody sees anything.
  let doors = newDoors()
  doors.enterHallOfFame = proc (people: seq[BestManager]) = discard
  newPeople(world, newQuietDisplay(readGameFonts().measure)).newWorldYear(doors)

proc playUntil*(year: WorldYear; isDone: proc (step: DayStep): bool) =
  ## Let the days go by until this is so before a step. Nobody is there for menus and saves.
  while not isDone(year.nextStep.get):
    let step = year.nextStep.get
    try: year.perform(step)
    except UnfinishedStep: discard
    year.goOn(step)

proc newWorldOn*(day: Date): World =
  ## A game that has gone on by itself, as if it had been saved in the main menu of this day: its
  ## morning is over.
  result = newInventedWorld()
  let (world, year) = (result, result.newYear)
  year.goOnAfterStart(isSavedGame = false)
  year.playUntil(proc (step: DayStep): bool =
    step == clubsLookForPlayers and world.game.today.get == day)
  year.perform(clubsLookForPlayers)

proc newSharedWorld*(): World =
  ## Three persons lead clubs of the Premier League, and the main menu is open on the first day.
  result = newInventedWorld()
  let clubs = result.clubsOf(englishPremier)
  for i, name in names: result.letJoin(clubs[i], name)
  let year = result.newYear
  year.goOnAfterStart(isSavedGame = false)
  year.playUntil(proc (step: DayStep): bool = step == menuOpens)
