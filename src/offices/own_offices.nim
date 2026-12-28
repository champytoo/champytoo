## All offices of a game without the original, put together, and what they do on each step of a day.

import ../io/comments_file
import ../mode/[club_info, football_year, front_office, main_menu, save_questions, team_fixtures]
import ../ui/display
import ../world/game_store
from ../sim/manager_tables import BestManager
from ../world/worlds import World
import doors, kept_bugs, own_backstage, own_club_archive, own_competition_archive, own_desk,
       own_fixture_office, own_front_office, own_match_day, own_people, own_scouting,
       own_year_office, person_doors

type OwnOffices* = ref object
  display: Display
  doors*: Doors ## between them
  desk*: OwnDesk
  backstage*: OwnBackstage
  front*: FrontOffice
  year*: OwnYearOffice
  matchDay*: OwnMatchDay
  lastSearch: LastSearch

proc connectClubs(doors: Doors; world: World; display: Display; kept: set[Bug]) =
  let archive = world.newClubArchive(display, doors)
  let fixtures = world.newFixtureOffice(display, doors)
  doors.openClubInfo = proc (club: ClubId) =
    display.showClubInfo(archive, club, forgetsJuly = forgottenJuly in kept)
  doors.openFixtures = proc (team: ClubId) = fixtures.showTeamFixtures(display, team)

proc newMatchDay(world: World; backstage: OwnBackstage; lines: seq[CommentLine];
                 kept: set[Bug]): OwnMatchDay =
  result = world.newMatchDay(backstage.display, backstage, backstage.doors, lines, kept.inMatches,
                             callsLateCupTied = lateSigningsCupTied in kept,
                             leavesTraces = commentTraces in kept)
  if watchedMatchesDiffer in kept: result.differWhenWatched

proc newOffices*(world: World; display: Display; doors: Doors; store: GameStore;
                 lines: seq[CommentLine]; kept: set[Bug];
                 beforeMenu: proc () {.gcsafe.} = nil): OwnOffices =
  ## Put everything together. The `lines` are what can be said about a match. All `doors` lead
  ## somewhere then, but for those to the pages of teams and people and to the end of the program,
  ## which the caller connects. `beforeMenu` is done each time that the main menu opens.
  let (people, backstage) = (world.newPeople(display, kept.inYear),
                             world.newBackstage(display, doors))
  backstage.mistakes = kept.inMatches
  backstage.overflowsDemands = Bug.overflowingDemands in kept
  backstage.hasDeadButton = deadCompetitionButton in kept
  result = OwnOffices(display: display, doors: doors, desk: world.newDesk(doors),
                      backstage: backstage, lastSearch: LastSearch(),
                      front: world.newFrontOffice(store, display, doors, beforeMenu))
  result.front.keepsWrongYear = wrongTransferYear in kept
  result.front.writesWrongPlaces = wrongPlaceEndings in kept
  result.front.overflowsTrust = Bug.overflowingTrust in kept
  result.front.lacksSpace = noSpaceForManagers in kept
  doors.connectClubs(world, display, kept)
  doors.connect(people)
  doors.connect(people, result.lastSearch, keepsWrongAges = wrongSearchAges in kept)
  doors.connectCompetitions(world, display, result.front, forgetsDutchDraw = noDutchDraw in kept)
  doors.enterHallOfFame = proc (people: seq[BestManager]) = store.enter(people)
  result.matchDay = world.newMatchDay(backstage, lines, kept)
  result.year = people.newYearOffice(doors, result.matchDay,
                                     letsBannedHolderPlay = bannedHolderPlays in kept)

template whileInMenu*(offices: OwnOffices; action: untyped) =
  ## Do something during which nobody misses a manager.
  offices.desk.isInMenu = true
  try: action
  finally: offices.desk.isInMenu = false

proc save(offices: OwnOffices; occasion: save_questions.Occasion) =
  if offices.display.isSavingMeant(occasion): offices.front.save(isSilent = false)

proc perform*(offices: OwnOffices; step: DayStep) =
  ## Do a step of the day from its beginning to its end.
  if step == menuOpens:
    offices.whileInMenu: offices.front.showMainMenu
  elif step == newYearIsSaved: offices.save(afterStatistics)
  elif step == seasonIsSaved: offices.save(beforeStatistics)
  elif step == longGameIsSaved: offices.save(fourWeeksLater)
  else: offices.year.perform(step)

proc playStep*(offices: OwnOffices) =
  ## Do the next step, and find out which one comes after it.
  let step = offices.year.nextStep.get
  offices.perform(step)
  offices.year.goOn(step)
