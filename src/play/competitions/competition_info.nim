## The pages about a competition: its matches, its draw, its tables, and how it ended in earlier
## years.

import std/sets
import ../../sim/competitions/[club_tables, competition_past, competition_ranks]
import ../../ui/[bars, competition_info as pages, display, list_pages, page, past_finals,
                 two_columns]
import ../../world/worlds except Direction
import ../matches/[day_fixtures, match_planner]
import ../menus/menus
import ../[doors, page_turning]
import best_players, club_tables as club_pages, competition_tables, european_places, organizer

type CompetitionArchive = ref object
  display: Display
  organizer: Organizer
  menus: Menus ## for the tables of players and clubs
  forgetsDutchDraw: bool ## as the original did, see `isDrawn`

template world(archive: CompetitionArchive): World = archive.organizer.world

template campaign(archive: CompetitionArchive; id: CompetitionId): Campaign =
  archive.world.campaigns[id]

proc showSeeds(archive: CompetitionArchive; id: CompetitionId) =
  let (world, display) = (archive.world, archive.display)
  let seeds = world.campaigns[id].seeds
  if seeds.len == 0: display.tell(nothingFound(id, "seeded teams"))
  else:
    display.browse(seeds.countGroups, proc (pages: Pages): Page =
      seedsPage(display.lettering, world.game, id, seeds, pages))

proc showEuropeanPlaces(archive: CompetitionArchive) =
  let (world, display) = (archive.world, archive.display)
  let countries = world.readRanking
  display.browse(countries.len.countCountryPages, proc (pages: Pages): Page =
    europeanPlacesPage(display.lettering, world.game, countries, pages))

proc showFinals(archive: CompetitionArchive; id: CompetitionId) =
  let (world, display) = (archive.world, archive.display)
  let finals = world.campaigns[id].finals
  if finals.len == 0: display.tell(noPastFinals(id))
  else:
    display.browse(finals.len.countPages, proc (pages: Pages): Page =
      pastFinalsPage(display.lettering, world.game, id, finals, pages))

proc tellQualifiers(archive: CompetitionArchive; id: CompetitionId) =
  template finals: untyped = archive.campaign(id).finals
  let holder = if finals.len > 0: finals[0].winner else: none(ClubId)
  archive.display.tell(archive.world.game.qualifiersNews(id, holder))

proc showMatches(archive: CompetitionArchive; id: CompetitionId; direction: Direction) =
  ## Show the next day with a match from today on, or the last one before today.
  let (organizer, display) = (archive.organizer.planner, archive.display)
  let day = organizer.findDay(id, direction)
  if day.isNone:
    display.tell(nothingFound(id, if direction == forward: "fixtures" else: "results"))
  else:
    var seen: HashSet[ClubId]
    organizer.showDay(display, DayWish(date: day.get, competition: some(id), canChangeDate: true),
                      seen)

proc showTables(archive: CompetitionArchive; id: CompetitionId) =
  ## As long as nobody was put in, all lines have the same team.
  template tables: untyped = archive.campaign(id).tables
  let isDrawn = tables.len > 0 and tables[0].lines.len > 1 and
    tables[0].lines[0].club != tables[0].lines[1].club
  if isDrawn: archive.organizer.showTables(archive.display, id, none(ClubId))
  else: archive.display.tell(nothingFound(id, "tables"))

proc showClubs(archive: CompetitionArchive; id: CompetitionId; kind: ClubTableKind) =
  archive.world.showClubTable(archive.display, id, kind, archive.menus.writesWrongPlaces)

proc showTopic(archive: CompetitionArchive; id: CompetitionId; topic: CompetitionTopic) =
  ## Show what a button leads to.
  template finals: CompetitionId = archive.world.game.finalStageOf(id).get(id)
  case topic
  of nextFixtures: archive.showMatches(id, forward)
  of lastResults: archive.showMatches(id, backward)
  of wholeDraw: archive.organizer.planner.showDraw(id)
  of tables: archive.showTables(id)
  of seededTeams: archive.showSeeds(id)
  of europeanPlaces: archive.showEuropeanPlaces
  of automaticQualifiers: archive.tellQualifiers(finals)
  of earlierWinners: archive.showFinals(finals)
  of playerTables: archive.menus.showPlayerTables(id)
  of teamForm: archive.showClubs(id, byForm)
  of attendance: archive.showClubs(id, byCrowds)

proc showCompetition(archive: CompetitionArchive; id: CompetitionId) =
  ## Show the page about a competition until the player leaves it.
  let (world, display) = (archive.world, archive.display)
  while true:
    display.show(competitionPage(display.lettering, world.game, id,
                                 Photo(file: world.campaigns[id].photo, isAlwaysShown: true),
                                 teamsInDraw = 2 * world.campaigns[id].ties.len,
                                 forgetsDutch = archive.forgetsDutchDraw))
    let number = display.ask
    if number == doneTarget: return
    archive.showTopic(id, CompetitionTopic.clicked(number))

proc connectCompetitions*(doors: Doors; world: World; display: Display; menus: Menus;
                          forgetsDutchDraw = false) =
  ## Let the doors lead to the pages of competitions and to their tables.
  let organizer = world.newOrganizer(display, doors)
  let archive = CompetitionArchive(display: display, organizer: organizer, menus: menus,
                                   forgetsDutchDraw: forgetsDutchDraw)
  let house {.cursor.} = doors # which owns what follows, not the other way around
  doors.openCompetition = proc (competition: CompetitionId) =
    inc house.openCompetitions
    archive.showCompetition(competition)
    dec house.openCompetitions
  doors.openTable = proc (competition: CompetitionId; team: Option[ClubId]) =
    organizer.showTables(display, competition, team)
