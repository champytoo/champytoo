## All parts of a game, put together, and what they do on each step of a day.

import ../io/comments_file
from ../sim/managers/manager_tables import BestManager
import ../ui/display
import ../world/game_store
from ../world/worlds import World
import competitions/competition_info
import days/[everybody, football_year, world_year]
import matches/[kept_bugs, match_host, match_sounds, match_planner, team_fixtures]
import menus/[main_menu, menus, save_questions]
import teams/[club_info, team_pages]
import transfers/scouting
import doors, person_doors, shown_world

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

template whileInMenu*(parts: GameParts; action: untyped) =
  ## Do something during which nobody misses a manager.
  parts.shownWorld.isInMenu = true
  try: action
  finally: parts.shownWorld.isInMenu = false

proc save(parts: GameParts; occasion: save_questions.Occasion) =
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
