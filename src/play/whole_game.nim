## The whole game, put together from all its parts, from the first menu until the player quits.

import std/options
import ../app/[photos, window_display]
import ../io/[comments_file, game_files]
import ../sim/random
import ../ui/[display, languages]
import ../world/game_store
import competitions/competition_pages
import countries/associations
import days/[everybody, football_year]
import managers/jobs
import matches/[arranging, fixtures, match_host, match_show, match_sounds]
import menus/[game_shelf, main_menu, menus, start]
import teams/[opened_pages, team_pages]
import transfers/[other_player, own_player, search, trade]
import doors, shown_world
from ../sim/managers/manager_tables import BestManager
from ../world/worlds import World, isEmpty

export game_shelf.Autosave, game_shelf.newAutosave

# --- Person doors ---
# What people decide on the pages of players and teams, for whoever opens these pages.

proc connect*(doors: Doors; people: People) =
  ## Let the doors lead to it.
  let (trade, display) = (people.newTrade, people.display)
  let house {.cursor.} = doors # which owns what follows, not the other way around
  doors.decideAboutOwn = proc (player: PlayerId) =
    house.whileDealing: display.decideAboutPlayer(trade, player)
  doors.decideAboutOther = proc (player: PlayerId; team: ClubId) =
    house.whileDealing: display.decideAboutOther(trade, player, team)
  doors.callUp = proc (player: PlayerId) = people.letPersonCallUp(player)
  doors.applyForJob = proc (person: ManagerId; team: ClubId) = people.letPersonApply(person, team)

proc connect*(doors: Doors; people: People; last: LastSearch; keepsWrongAges = false) =
  ## Let the door lead to the search. Whoever is found there is wanted by the team that looks.
  doors.openSearch = proc (team: ClubId; isShortlist: bool) =
    let world = people.world
    world.game.offeredClub = some(team)
    people.display.searchPlayers(Scouting(people: people, last: last, team: team), isShortlist,
                                 keepsWrongAges)
    world.game.offeredClub = none(ClubId)

# --- Game parts ---
# All parts of a game, put together, and what they do on each step of a day.

type GameParts* = ref object
  display: Display
  doors*: Doors ## between them
  shownWorld*: ShownWorld
  teamPages*: TeamPages
  menus*: Menus
  year*: WorldYear
  matchHost*: MatchHost
  lastSearch: LastSearch

proc connectClubs(doors: Doors; world: World; display: Display; kept: set[Bug]) =
  let planner = world.newMatchPlanner(display, doors)
  let house {.cursor.} = doors # which owns what follows, not the other way around
  doors.openClubInfo = proc (club: ClubId) =
    world.showClubInfo(display, house, club, forgetsJuly = forgottenJuly in kept)
  doors.openFixtures = proc (team: ClubId) = planner.showTeamFixtures(display, team)

proc newMatchHost(world: World; teamPages: TeamPages; lines: seq[CommentLine];
                  kept: set[Bug]): MatchHost =
  result = world.newMatchHost(teamPages.display, teamPages, teamPages.doors, lines, kept.inMatches,
                              callsLateCupTied = lateSigningsCupTied in kept,
                              leavesTraces = commentTraces in kept)
  if watchedMatchesDiffer in kept: result.differWhenWatched

proc newGameParts*(world: World; display: Display; doors: Doors; store: GameStore;
                   lines: seq[CommentLine]; kept: set[Bug];
                   beforeMenu: proc () {.gcsafe.} = nil): GameParts =
  ## Put everything together. The `lines` are what can be said about a match. All `doors` lead
  ## somewhere then, but for those to the pages of teams and people and to the end of the program,
  ## which the caller connects. `beforeMenu` is done each time that the main menu opens.
  let (people, teamPages) = (world.newPeople(display, kept),
                             world.newTeamPages(display, doors))
  teamPages.mistakes = kept.inMatches
  teamPages.kept = kept
  teamPages.hasDeadButton = deadCompetitionButton in kept
  result = GameParts(display: display, doors: doors, shownWorld: world.newShownWorld(doors),
                     teamPages: teamPages, lastSearch: LastSearch(),
                     menus: world.newMenus(store, display, doors, beforeMenu))
  result.menus.keepsWrongYear = wrongTransferYear in kept
  result.menus.writesWrongPlaces = wrongPlaceEndings in kept
  result.menus.overflowsTrust = overflowingTrust in kept
  result.menus.lacksSpace = noSpaceForManagers in kept
  doors.connectClubs(world, display, kept)
  doors.connect(people)
  doors.connect(people, result.lastSearch, keepsWrongAges = wrongSearchAges in kept)
  doors.connectCompetitions(world, display, result.menus, forgetsDutchDraw = noDutchDraw in kept)
  doors.enterHallOfFame = proc (people: seq[BestManager]) = store.enter(people)
  result.matchHost = world.newMatchHost(teamPages, lines, kept)
  result.matchHost.useSounds(newMatchSounds(display, store))
  result.year = people.newWorldYear(doors, result.matchHost,
                                    letsBannedHolderPlay = bannedHolderPlays in kept)

template whileInMenu(parts: GameParts; action: untyped) =
  ## Do something during which nobody misses a manager.
  parts.shownWorld.isInMenu = true
  try: action
  finally: parts.shownWorld.isInMenu = false

proc save(parts: GameParts; occasion: SaveOccasion) =
  if parts.display.isSavingMeant(occasion): parts.menus.save(isSilent = false)

proc perform*(parts: GameParts; step: DayStep) =
  ## Do a step of the day from its beginning to its end.
  if step == menuOpens:
    parts.whileInMenu: parts.menus.showMainMenu
  elif step == newYearIsSaved: parts.save(afterStatistics)
  elif step == seasonIsSaved: parts.save(beforeStatistics)
  elif step == longGameIsSaved: parts.save(fourWeeksLater)
  else: parts.year.perform(step)

proc playStep*(parts: GameParts) =
  ## Do the next step, and find out which one comes after it.
  let step = parts.year.nextStep.get
  parts.perform(step)
  parts.year.goOn(step)

# --- Whole game ---
# The whole game, from the first menu until the player quits.

type
  WholeGame = ref object
    parts: GameParts
    world*: World
    folder: string ## of the original's files
    places: seq[Place] ## that may have games of the original
    store: GameStore
    autosave: Autosave
    kept: set[Bug] ## of the original, because the player wants them
    display: WindowDisplay
    remember: proc (folder: string) {.gcsafe.}
  PlayerQuit = object of CatchableError ## The player ends the program inside the game.

proc keepPlace(game: WholeGame) =
  ## This is a moment from which the game can go on another time. The speed of matches may have
  ## changed in one.
  game.store.keepPreferences(game.display.preferences, game.display.matchSpeed)
  let step = game.parts.year.nextStep
  if step.isSome: game.autosave.copy(game.world, game.store, step.get)

proc playSteps(game: WholeGame) =
  ## Let the days go by.
  while true:
    if game.autosave.isCopyDue: game.keepPlace
    game.parts.playStep

proc newWholeGame*(display: WindowDisplay; gameFolder, saveFolder: string; luck: Random;
                   autosave: Autosave; places: seq[Place] = @[]; kept: set[Bug] = {};
                   remember: proc (folder: string) {.gcsafe.} = nil): WholeGame =
  ## Put everything together. The original's files come from one folder, and saved games are in the
  ## other. Games of the original are looked for in the `places` first, and its bugs can be `kept`.
  ## Another folder that the player names is told to `remember`, for the next time.
  let game = WholeGame(world: World(random: luck), folder: gameFolder, places: places,
                       store: newGameStore(saveFolder), autosave: autosave, kept: kept,
                       display: display, remember: remember)
  let lines = openOfficial(gameFolder).readLines
  game.parts = game.world.newGameParts(display, newDoors(), game.store, lines, kept,
                                       beforeMenu = proc () = game.keepPlace)
  display.game = game.parts.shownWorld
  (display.preferences, display.matchSpeed) = (game.store.preferences, game.store.matchSpeed)
  game.parts.doors.connect(display, game.parts.teamPages, kept)
  game.parts.doors.leave = proc () = raise newException(PlayerQuit, "the player quits")
  game

proc useFiles(game: WholeGame; folder: string) =
  ## Take the photos and comments from a folder, which the player may have named just now.
  if folder != game.folder and game.remember != nil: game.remember(folder)
  game.folder = folder
  game.display.photos.useFiles(openGameFiles(folder))
  game.parts.matchHost.useComments(openOfficial(folder).readLines)

proc start(game: WholeGame) =
  ## Begin with the first menu.
  let shelf = game.world.newShelf(game.store, game.folder, game.autosave, game.places, game.kept,
                                  proc (folder: string) = game.useFiles(folder))
  let rules = NewGameRules(warnsOfSpace: wrongSpaceMessage in game.kept,
                           runsTitleTogether: joinedGameTitle in game.kept)
  var isSaved = false
  game.parts.whileInMenu: isSaved = game.parts.menus.showStart(shelf, rules)
  if shelf.nextStep.isSome: game.parts.year.resume(shelf.nextStep.get)
  # Somebody may have saved a game whose first season could not begin yet.
  else: game.parts.year.goOnAfterStart(isSaved and not game.world.calendar.isEmpty)

proc keepForNextTime(game: WholeGame) =
  game.store.keepPreferences(game.display.preferences, game.display.matchSpeed)
  try: game.autosave.write(game.store)
  except IOError, OSError:
    raise newException(IOError,
      tr("The game could not be kept for the next time, so all since the last save is lost.") &
      "\n\n" & getCurrentExceptionMsg())

proc play*(game: WholeGame) =
  ## Play until the player quits. `PlayerLeft` comes out of it when they close the window.
  try:
    game.start
    game.playSteps
  except PlayerQuit: discard
  finally:
    game.parts.doors.close
    game.parts = nil # which knows the game
    game.keepForNextTime # also if something went wrong
