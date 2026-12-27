## A game of the port alone, from the front menu until the player quits. It is unfinished.
##
## Nothing is left out in silence: what nobody has made for a world yet is told to the player. If a
## day needs it, the main menu opens, where the game can be saved and looked at, but the day does
## not go on.

import std/options
import ../app/[journal, window_display]
import ../io/[comments_file, official_files]
import ../mode/[club_info, football_year, front_office, main_menu, new_game, save_questions, start,
                team_fixtures]
import ../ui/[display, notices]
import ../world/game_store
from ../host/sentences import commentaryFile
from ../sim/manager_tables import BestManager
from ../world/worlds import World
import doors, own_associations, own_autosave, own_backstage, own_club_archive,
       own_competition_archive, own_desk, own_fixture_office, own_front_office, own_match_day,
       own_people, own_scouting, own_shelf, own_transfer_office, own_year_office
export own_autosave.Autosave, own_autosave.newAutosave

type
  OwnGame* = ref object
    display: WindowDisplay
    doors: Doors
    desk: OwnDesk
    front: FrontOffice
    year: OwnYearOffice
    world*: World
    folder: string ## of the original's files
    store: GameStore
    autosave: Autosave
    lastSearch: LastSearch
    hasSeenMenu: bool ## Has the player seen the main menu of this game?
  PlayerQuit = object of CatchableError ## The player ends the program inside the game.

proc tellMissing(display: Display; what: string) =
  display.tell(Message(heading: gameName, title: "Not Finished Yet", text: what))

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

proc keepPlace(game: OwnGame; isMenuOpen: bool) =
  ## This is a moment from which the game can go on another time.
  let step = game.year.nextStep
  if step.isNone or not game.display.isQuiet or not game.autosave.isCopyDue: return
  let store = game.store
  game.autosave.copy(game.world, store, Whereabouts(
    slot: store.slot.get, name: store.nameOf(store.slot.get), step: step.get,
    isMenuOpen: isMenuOpen, hasSeenMenu: game.hasSeenMenu, display: game.display.state,
    lastSearch: game.lastSearch.criteria, bestManagers: store.bestManagers))
  game.display.journal.beginAnew

template whileInMenu(game: OwnGame; action: untyped) =
  ## Do something during which nobody misses a manager.
  game.desk.isInMenu = true
  try: action
  finally: game.desk.isInMenu = false

proc openMenu(game: OwnGame) =
  game.hasSeenMenu = true
  game.whileInMenu: game.front.showMainMenu

proc save(game: OwnGame; occasion: save_questions.Occasion) =
  if game.display.isSavingMeant(occasion): game.front.save(isSilent = false)

proc perform(game: OwnGame; step: DayStep) =
  ## Do a step of the day, and find out which one comes next.
  if step == menuOpens: game.openMenu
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

proc tellMissing(game: OwnGame; step: string) =
  ## Say why the days do not go by, and what the player can do all the same.
  game.display.tellMissing("The game cannot go on from here yet. This version still lacks the " &
    "part in which " & step & ". >But you can look at everything and save the game. Click Done " &
    "to go back to the main menu.")

proc playSteps(game: OwnGame) =
  ## Let the days go by. A step that is missing is tried again whenever the player goes on from the
  ## main menu. They only hear of it then, or it would look like the end of a game that has just
  ## begun.
  while true:
    game.keepPlace(isMenuOpen = false)
    try: game.perform(game.year.nextStep.get)
    except UnfinishedStep as missing:
      if game.hasSeenMenu: game.tellMissing(missing.msg)
      game.openMenu

proc newMatchDay(world: World; display: Display; doors: Doors; gameFolder: string): OwnMatchDay =
  ## With the comments from the original's files.
  let lines = openOfficial(gameFolder)(commentaryFile).readComments
  world.newMatchDay(display, world.newBackstage(display, doors), doors, lines)

proc connectHall(doors: Doors; store: GameStore) =
  ## Let the best managers of all games be kept with the saved ones.
  doors.enterHallOfFame = proc (people: seq[BestManager]) = store.enter(people)

proc newOwnGame*(display: WindowDisplay; gameFolder, saveFolder: string; luck: Random;
                 autosave: Autosave): OwnGame =
  ## Put everything together. The original's files come from one folder, and saved games are in the
  ## other.
  let (world, store) = (World(random: luck), newGameStore(saveFolder))
  let doors = world.newConnectedDoors(display)
  let desk = world.newDesk(doors)
  let people = world.newPeople(display)
  display.desk = desk
  let lastSearch = LastSearch()
  doors.connect(people)
  doors.connect(people, lastSearch)
  doors.callUp = proc (player: PlayerId) = people.letPersonCallUp(player)
  doors.connectHall(store)
  let year = people.newYearOffice(doors, world.newMatchDay(display, doors, gameFolder))
  let game = OwnGame(display: display, doors: doors, desk: desk, year: year, world: world,
                     folder: gameFolder, store: store, autosave: autosave, lastSearch: lastSearch)
  game.front = world.newFrontOffice(store, display, doors,
                                    beforeMenu = proc () = game.keepPlace(isMenuOpen = true))
  doors.connectCompetitions(world, display, game.front)
  store.isPast = proc (): bool = display.journal.isRepeating
  game

proc start(game: OwnGame) =
  ## Go on where the window was closed, or begin with the first menu.
  let kept = game.autosave.restore(game.world, game.store)
  if kept.isSome:
    let place = kept.get.place
    game.year.resume(place.step)
    game.hasSeenMenu = place.hasSeenMenu
    game.lastSearch.criteria = place.lastSearch
    game.display.resume(place.display, kept.get.notes)
    if place.isMenuOpen and place.step != menuOpens: game.openMenu
    return
  var isSaved = false
  game.whileInMenu:
    isSaved = game.front.showStart(game.world.newShelf(game.store, game.folder), NewGameRules())
  # Somebody may have saved a game whose first season could not begin yet.
  game.year.goOnAfterStart(isSaved and not game.world.calendar.isEmpty)

proc play*(game: OwnGame) =
  ## Play until the player quits. `PlayerLeft` comes out of it when they close the window.
  try:
    game.start
    game.playSteps
  except PlayerQuit: game.autosave.setAside # who quits inside the game is done with it
  except PlayerLeft:
    game.autosave.write(game.store, game.display.journal.notes)
    raise
  finally:
    game.doors.close
    game.front = nil # which knows the game
