## A game of the port alone, from the first menu until the player quits.

import std/options
import ../app/[photos, window_display]
import ../io/[comments_file, game_files, official_files]
import ../mode/[football_year, game_shelf, new_game, start]
import ../sim/random
import ../world/game_store
from ../world/worlds import World, isEmpty
import doors, kept_bugs, own_autosave, own_desk, own_match_day, own_offices, own_shelf,
       own_year_office
export own_autosave.Autosave, own_autosave.newAutosave

type
  OwnGame* = ref object
    offices: OwnOffices
    world*: World
    folder: string ## of the original's files
    places: seq[Place] ## that may have games of the original
    store: GameStore
    autosave: Autosave
    kept: set[Bug] ## of the original, because the player wants them
    display: WindowDisplay
    remember: proc (folder: string) {.gcsafe.}
  PlayerQuit = object of CatchableError ## The player ends the program inside the game.

proc keepPlace(game: OwnGame) =
  ## This is a moment from which the game can go on another time. The speed of matches may have
  ## changed in one.
  game.store.keepPreferences(game.display.preferences, game.display.matchSpeed)
  let step = game.offices.year.nextStep
  if step.isSome: game.autosave.copy(game.world, game.store, step.get)

proc playSteps(game: OwnGame) =
  ## Let the days go by.
  while true:
    if game.autosave.isCopyDue: game.keepPlace
    game.offices.playStep

proc readLines(folder: string): seq[CommentLine] =
  openOfficial(folder)(commentaryFile).readComments

proc newOwnGame*(display: WindowDisplay; gameFolder, saveFolder: string; luck: Random;
                 autosave: Autosave; places: seq[Place] = @[]; kept: set[Bug] = {};
                 remember: proc (folder: string) {.gcsafe.} = nil): OwnGame =
  ## Put everything together. The original's files come from one folder, and saved games are in the
  ## other. Games of the original are looked for in the `places` first, and its bugs can be `kept`.
  ## Another folder that the player names is told to `remember`, for the next time.
  let game = OwnGame(world: World(random: luck), folder: gameFolder, places: places,
                     store: newGameStore(saveFolder), autosave: autosave, kept: kept,
                     display: display, remember: remember)
  game.offices = game.world.newOffices(display, newDoors(), game.store, gameFolder.readLines, kept,
                                       beforeMenu = proc () = game.keepPlace)
  display.desk = game.offices.desk
  (display.preferences, display.matchSpeed) = (game.store.preferences, game.store.matchSpeed)
  game.offices.doors.connect(display, game.offices.backstage, kept)
  game.offices.doors.leave = proc () = raise newException(PlayerQuit, "the player quits")
  game

proc useFiles(game: OwnGame; folder: string) =
  ## Take the photos and comments from a folder, which the player may have named just now.
  if folder != game.folder and game.remember != nil: game.remember(folder)
  game.folder = folder
  game.display.photos.useFiles(openGameFiles(folder))
  game.offices.matchDay.useComments(folder.readLines)

proc start(game: OwnGame) =
  ## Begin with the first menu.
  let shelf = game.world.newShelf(game.store, game.folder, game.autosave, game.places, game.kept,
                                  proc (folder: string) = game.useFiles(folder))
  let rules = NewGameRules(warnsOfSpace: wrongSpaceMessage in game.kept,
                           runsTitleTogether: joinedGameTitle in game.kept)
  var isSaved = false
  game.offices.whileInMenu: isSaved = game.offices.front.showStart(shelf, rules)
  if shelf.nextStep.isSome: game.offices.year.resume(shelf.nextStep.get)
  # Somebody may have saved a game whose first season could not begin yet.
  else: game.offices.year.goOnAfterStart(isSaved and not game.world.calendar.isEmpty)

proc keepForNextTime(game: OwnGame) =
  game.store.keepPreferences(game.display.preferences, game.display.matchSpeed)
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
    game.offices.doors.close
    game.offices = nil # which knows the game
    game.keepForNextTime # also if something went wrong
