## The whole game, put together from all its parts, from the first menu until the player quits the
## program.

import std/options
import ../app/[crashes, window_display]
from ../app/sdl import version
import ../io/comments_file
import ../sim/random
import ../ui/[display, languages]
import ../world/game_store
import competitions/competition_pages
import countries/associations
import days/[everybody, football_year]
import managers/job_days
import matches/[arranging, fixtures, match_host, match_show, match_sounds]
import menus/[game_shelf, main_menu, menus, start]
import teams/[opened_pages, team_pages]
import transfers/[other_player, own_player, search, trade]
import doors, shown_world
from ../sim/managers/manager_tables import BestManager
from ../world/worlds import World, isEmpty

export game_shelf.Autosave, game_shelf.newAutosave

# --- Decisions of people ---

proc connect*(doors: Doors; people: People) =
  ## Let the doors lead to what people decide on the pages of players and teams, and to the search
  ## for players.
  let (trade, display, last) = (people.newTrade, people.display, LastSearch())
  let house {.cursor.} = doors # which owns what follows, not the other way around
  doors.decideAboutOwn = proc (player: PlayerId) =
    house.whileDealing: display.decideAboutPlayer(trade, player)
  doors.decideAboutOther = proc (player: PlayerId; team: ClubId) =
    house.whileDealing: display.decideAboutOther(trade, player, team)
  doors.callUp = proc (player: PlayerId) = people.letPersonCallUp(player)
  doors.applyForJob = proc (person: ManagerId; team: ClubId) = people.letPersonApply(person, team)
  doors.openSearch = proc (team: ClubId; isShortlist: bool) =
    people.world.game.offeredClub = some(team) # who wants whoever is found
    display.searchPlayers(Scouting(people: people, last: last, team: team), isShortlist)
    people.world.game.offeredClub = none(ClubId)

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

proc connectClubs(doors: Doors; world: World; display: Display; kept: set[Bug]) =
  let planner = world.newMatchPlanner(display, doors, kept)
  let house {.cursor.} = doors # which owns what follows, not the other way around
  doors.openClubInfo = proc (club: ClubId) =
    world.showClubInfo(display, house, club, kept)
  doors.openFixtures = proc (team: ClubId) = planner.showTeamFixtures(team)

proc newGameParts*(world: World; display: Display; doors: Doors; store: GameStore;
                   lines: seq[CommentLine]; kept: set[Bug];
                   beforeMenu: proc () {.gcsafe.} = nil): GameParts =
  ## Put everything together. The `lines` are what can be said about a match. All `doors` lead
  ## somewhere then, but for those to the pages of teams and people and to the end of the program,
  ## which the caller connects. `beforeMenu` is done each time that the main menu opens.
  let people = world.newPeople(display, kept)
  let teamPages = world.newTeamPages(display, doors, kept)
  result = GameParts(display: display, doors: doors, shownWorld: world.newShownWorld(doors),
                     teamPages: teamPages,
                     menus: world.newMenus(store, display, doors, kept, beforeMenu))
  doors.connectClubs(world, display, kept)
  doors.connect(people)
  doors.connectCompetitions(world, display, result.menus, forgetsDutchDraw = noDutchDraw in kept)
  doors.enterHallOfFame = proc (people: seq[BestManager]) = store.enter(people)
  result.matchHost = teamPages.newMatchHost(lines, leavesTraces = commentTraces in kept)
  if watchedMatchesDiffer in kept: result.matchHost.differWhenWatched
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
# The whole game, from the first menu until the player quits the program. Whoever quits only their
# game comes back to the first menu, and all parts are put together anew.

type
  WholeGame = ref object
    parts: GameParts
    world*: World
    places: seq[string] ## that may have games of the original
    store: GameStore
    autosave: Autosave
    kept: set[Bug] ## of the original, because the player wants them
    display: WindowDisplay
  ProgramQuit = object of CatchableError ## The player leaves the program from the first menu.

proc keepPlace(game: WholeGame) =
  ## This is a moment from which the game can go on another time. The speed of matches may have
  ## changed in one.
  game.store.keepSettings(game.display.settings)
  let step = game.parts.year.nextStep
  if step.isSome: game.autosave.copy(game.world, game.store, step.get)

proc playSteps(game: WholeGame) =
  ## Let the days go by.
  while true:
    if game.autosave.isCopyDue: game.keepPlace
    game.parts.playStep

proc putTogether(game: WholeGame) =
  ## Get ready for the first menu.
  let lines = game.store.library.openUsual.readLines
  game.parts = game.world.newGameParts(game.display, newDoors(), game.store, lines, game.kept,
                                       beforeMenu = proc () = game.keepPlace)
  game.parts.menus.version = version
  game.parts.matchHost.saysHow = true
  game.display.game = game.parts.shownWorld
  let doors = game.parts.doors
  doors.connect(game.display, game.parts.teamPages)
  doors.quitGame = proc () = raise newException(PlayerQuit, "the player quits")
  doors.quitProgram = proc () = raise newException(ProgramQuit, "the player quits")

proc newWholeGame*(display: WindowDisplay; gameFolder, saveFolder: string; luck: Random;
                   autosave: Autosave; places: seq[string] = @[]; kept: set[Bug] = {}): WholeGame =
  ## Put everything together. A copy of the original can be in one folder, or it is "". What the
  ## player saves or brings goes into the other. Games of the original are looked for in the
  ## `places` first, and its bugs can be `kept`.
  result = WholeGame(world: World(random: luck), places: places,
                     store: newGameStore(saveFolder, gameFolder), autosave: autosave, kept: kept,
                     display: display)
  display.settings = result.store.settings
  display.usePhotos(result.store.findPhotos)
  result.store.writer.prepare = coverThread
  result.putTogether

proc useFiles(game: WholeGame) =
  ## Take the photos and comments that there are now. The player may have brought some.
  game.display.usePhotos(game.store.findPhotos)
  game.parts.matchHost.useComments(game.store.library.openUsual.readLines)

proc start(game: WholeGame) =
  ## Begin with the first menu.
  let shelf = game.world.newShelf(game.store, game.autosave, game.places, game.kept,
                                  proc () = game.useFiles)
  let rules = NewGameRules(warnsOfSpace: wrongSpaceMessage in game.kept,
                           runsTitleTogether: joinedGameTitle in game.kept,
                           forgetsLeagues: forgottenLeagues in game.kept)
  var isSaved = false
  game.parts.whileInMenu: isSaved = game.parts.menus.showStart(shelf, rules)
  if shelf.nextStep.isSome: game.parts.year.resume(shelf.nextStep.get)
  # Somebody may have saved a game whose first season could not begin yet.
  else: game.parts.year.goOnAfterStart(isSaved and not game.world.calendar.isEmpty)

proc keepForNextTime(game: WholeGame) =
  game.store.keepSettings(game.display.settings)
  try: game.autosave.write(game.store)
  except IOError, OSError:
    raise newException(IOError,
      tr("The game could not be kept for the next time, so all since the last save is lost.") &
      "\n\n" & getCurrentExceptionMsg())

proc leave(game: WholeGame) =
  ## Go away from the pages, and keep what was played.
  game.parts.doors.close
  game.parts = nil # which knows the game
  game.keepForNextTime

proc playOnce(game: WholeGame): bool =
  ## Play from the first menu until the player quits. Do they want to see it again?
  result = false
  try:
    game.start
    game.playSteps
  except PlayerQuit: result = true
  except ProgramQuit: discard
  except PlayerLeft:
    game.leave
    raise
  except Exception as problem:
    # If the game cannot be kept either, the player hears of both.
    try: game.leave
    except Exception as other: problem.msg.add "\n\n" & other.msg
    raise
  game.leave

proc play*(game: WholeGame) =
  ## Play until the player quits the program. `PlayerLeft` comes out of it when they close
  ## the window.
  while game.playOnce:
    game.autosave.forget
    game.world = World(random: game.world.random)
    game.putTogether
