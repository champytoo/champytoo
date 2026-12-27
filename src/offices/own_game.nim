## A game of the port alone, from the front menu until the player quits. It is unfinished.
##
## Nothing is left out in silence: what nobody has made for a world yet is told to the player. If a
## day needs it, the main menu opens again, where the game can be saved and looked at, but the day
## does not go on.

import std/options
import ../app/window_display
import ../mode/[club_info, football_year, front_office, main_menu, new_game, save_questions, start,
                team_fixtures]
import ../ui/[display, notices]
import ../world/game_store
from ../world/worlds import World
import doors, own_backstage, own_club_archive, own_competition_archive, own_desk,
       own_fixture_office, own_front_office, own_people, own_shelf, own_transfer_office,
       own_year_office

type
  OwnGame = ref object
    display: Display
    doors: Doors
    desk: OwnDesk
    front: FrontOffice
    year: OwnYearOffice
  PlayerQuit = object of CatchableError ## The player ends the program inside the game.

proc tellMissing(display: Display; what: string) =
  display.tell(Message(heading: gameName, title: "Not Finished", text: what))

proc newConnectedDoors(world: World; display: WindowDisplay): Doors =
  ## All ways from one page to the next that there are by now.
  let doors = newDoors(proc (what: string) = display.tellMissing(what))
  doors.connect(display, world.newBackstage(display, doors))
  let archive = world.newClubArchive(display, doors)
  let fixtures = world.newFixtureOffice(display, doors)
  doors.openClubInfo = proc (club: ClubId) =
    display.showClubInfo(archive, club, forgetsJuly = false)
  doors.openFixtures = proc (team: ClubId) = fixtures.showTeamFixtures(display, team)
  doors.leave = proc () = raise newException(PlayerQuit, "the player quits")
  doors

template whileInMenu(game: OwnGame; action: untyped) =
  ## Do something during which nobody misses a manager.
  game.desk.isInMenu = true
  try: action
  finally: game.desk.isInMenu = false

proc save(game: OwnGame; occasion: save_questions.Occasion) =
  if game.display.isSavingMeant(occasion): game.front.save(isSilent = false)

proc perform(game: OwnGame; step: DayStep) =
  ## Do a step of the day, and find out which one comes next.
  if step == menuOpens:
    game.whileInMenu: game.front.showMainMenu
  elif step == newYearIsSaved: game.save(afterStatistics)
  elif step == seasonIsSaved: game.save(beforeStatistics)
  elif step == longGameIsSaved: game.save(fourWeeksLater)
  elif step == talksGoOn:
    game.doors.whileDealing: game.year.playStep
    return
  else:
    game.year.playStep
    return
  game.year.goOn(step)

proc playSteps(game: OwnGame) =
  ## Let the days go by. A step that is missing is tried again whenever the player goes on.
  while true:
    try: game.perform(game.year.nextStep.get)
    except UnfinishedStep as missing:
      game.display.tellMissing(missing.msg)
      game.whileInMenu: game.front.showMainMenu

proc playOwnGame*(display: WindowDisplay; gameFolder, saveFolder: string; luck: Random) =
  ## Play. The original's files come from one folder, and saved games are in the other.
  let world = World(random: luck)
  let doors = world.newConnectedDoors(display)
  let desk = world.newDesk(doors)
  display.desk = desk
  let store = newGameStore(saveFolder)
  let people = world.newPeople(display)
  doors.connect(people)
  let front = world.newFrontOffice(store, display, doors)
  doors.connectCompetitions(world, display, front)
  let game = OwnGame(display: display, doors: doors, desk: desk, front: front,
                     year: people.newYearOffice(doors))
  try:
    var isSaved = false
    game.whileInMenu:
      isSaved = game.front.showStart(world.newShelf(store, gameFolder), NewGameRules())
    # Somebody may have saved a game whose first season could not begin yet.
    game.year.goOnAfterStart(isSaved and not world.calendar.isEmpty)
    game.playSteps
  except PlayerQuit: discard
