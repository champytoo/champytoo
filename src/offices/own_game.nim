## A game of the port alone, from the first menu until the player quits.

import std/options
import ../app/window_display
import ../io/[comments_file, official_files]
import ../mode/[club_info, football_year, front_office, game_shelf, main_menu, new_game,
                save_questions, start, team_fixtures]
import ../ui/display
import ../world/game_store
from ../original_saves/sentences import commentaryFile
from ../sim/manager_tables import BestManager
from ../world/worlds import World
import doors, kept_bugs, own_autosave, own_backstage, own_club_archive, own_competition_archive,
       own_desk, own_fixture_office, own_front_office, own_match_day, own_people, own_scouting,
       own_shelf, own_year_office, person_doors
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
    places: seq[Place] ## that may have games of the original
    store: GameStore
    autosave: Autosave
    lastSearch: LastSearch
    kept: set[Bug] ## of the original, because the player wants them
  PlayerQuit = object of CatchableError ## The player ends the program inside the game.

proc newBackstage(world: World; display: Display; doors: Doors; kept: set[Bug]): OwnBackstage =
  result = world.newBackstage(display, doors)
  result.mistakes = kept.inMatches

proc newConnectedDoors(world: World; display: WindowDisplay; kept: set[Bug]): Doors =
  ## The ways from one page to the next.
  let doors = newDoors()
  doors.connect(display, world.newBackstage(display, doors, kept), kept)
  let archive = world.newClubArchive(display, doors)
  let fixtures = world.newFixtureOffice(display, doors)
  doors.openClubInfo = proc (club: ClubId) =
    display.showClubInfo(archive, club, forgetsJuly = forgottenJuly in kept)
  doors.openFixtures = proc (team: ClubId) = fixtures.showTeamFixtures(display, team)
  doors.leave = proc () = raise newException(PlayerQuit, "the player quits")
  doors

proc keepPlace(game: OwnGame) =
  ## This is a moment from which the game can go on another time.
  let step = game.year.nextStep
  if step.isSome: game.autosave.copy(game.world, game.store, step.get)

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
  ## Let the days go by.
  while true:
    if game.autosave.isCopyDue: game.keepPlace
    game.perform(game.year.nextStep.get)

proc newMatchDay(world: World; display: Display; doors: Doors; gameFolder: string;
                 kept: set[Bug]): OwnMatchDay =
  ## With the comments from the original's files.
  let lines = openOfficial(gameFolder)(commentaryFile).readComments
  result = world.newMatchDay(display, world.newBackstage(display, doors, kept), doors, lines,
                             kept.inMatches, callsLateCupTied = lateSigningsCupTied in kept,
                             leavesTraces = commentTraces in kept)
  if watchedMatchesDiffer in kept: result.differWhenWatched

proc connectHall(doors: Doors; store: GameStore) =
  ## Let the best managers of all games be kept with the saved ones.
  doors.enterHallOfFame = proc (people: seq[BestManager]) = store.enter(people)

proc newOwnGame*(display: WindowDisplay; gameFolder, saveFolder: string; luck: Random;
                 autosave: Autosave; places: seq[Place] = @[]; kept: set[Bug] = {}): OwnGame =
  ## Put everything together. The original's files come from one folder, and saved games are in the
  ## other. Games of the original are looked for in the `places` first, and its bugs can be `kept`.
  let (world, store) = (World(random: luck), newGameStore(saveFolder))
  let doors = world.newConnectedDoors(display, kept)
  let desk = world.newDesk(doors)
  let people = world.newPeople(display, kept.inYear)
  display.desk = desk
  let lastSearch = LastSearch()
  doors.connect(people)
  doors.connect(people, lastSearch, keepsWrongAges = wrongSearchAges in kept)
  doors.connectHall(store)
  let year = people.newYearOffice(doors, world.newMatchDay(display, doors, gameFolder, kept),
                                  letsBannedHolderPlay = bannedHolderPlays in kept)
  let game = OwnGame(display: display, doors: doors, desk: desk, year: year, world: world,
                     folder: gameFolder, store: store, autosave: autosave, lastSearch: lastSearch,
                     places: places, kept: kept)
  game.front = world.newFrontOffice(store, display, doors,
                                    beforeMenu = proc () = game.keepPlace)
  game.front.keepsWrongYear = wrongTransferYear in kept
  game.front.writesWrongPlaces = wrongPlaceEndings in kept
  game.front.overflowsTrust = Bug.overflowingTrust in kept
  doors.connectCompetitions(world, display, game.front,
                            forgetsDutchDraw = noDutchDraw in kept)
  game

proc start(game: OwnGame) =
  ## Begin with the first menu.
  let shelf = game.world.newShelf(game.store, game.folder, game.autosave, game.places,
                                  game.kept)
  let rules = NewGameRules(warnsOfSpace: wrongSpaceMessage in game.kept,
                           runsTitleTogether: joinedGameTitle in game.kept)
  var isSaved = false
  game.whileInMenu: isSaved = game.front.showStart(shelf, rules)
  if shelf.nextStep.isSome: game.year.resume(shelf.nextStep.get)
  # Somebody may have saved a game whose first season could not begin yet.
  else: game.year.goOnAfterStart(isSaved and not game.world.calendar.isEmpty)

proc keepForNextTime(game: OwnGame) =
  try: game.autosave.write(game.store)
  except IOError, OSError:
    raise newException(IOError, "The game could not be kept for the next time, so all since the " &
      "last save is lost.\n\n" & getCurrentExceptionMsg())

proc play*(game: OwnGame) =
  ## Play until the player quits. `PlayerLeft` comes out of it when they close the window.
  try:
    game.start
    game.playSteps
  except PlayerQuit: discard
  finally:
    game.doors.close
    game.front = nil # which knows the game
    game.keepForNextTime # also if something went wrong
