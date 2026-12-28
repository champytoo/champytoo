## The pages about a competition: its matches, its draw, its tables, and how it ended in earlier
## years.

import std/sets
import ../mode/[club_tables as club_pages, front_office, page_turning]
import ../sim/[club_tables, competition_past, competition_ranks]
import ../ui/[bars, competition_info as pages, display, list_pages, page, past_finals,
    two_columns]
import ../world/worlds except Direction
import competition_office, competition_tables, day_fixtures, doors, european_places, fixture_office

type CompetitionArchive = ref object
  display: Display
  office: CompetitionOffice
  front: FrontOffice ## for the tables of players and clubs
  forgetsDutchDraw: bool ## as the original did, see `isDrawn`

template world(archive: CompetitionArchive): World = archive.office.world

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
  let (office, display) = (archive.office.fixtures, archive.display)
  let day = office.findDay(id, direction)
  if day.isNone:
    display.tell(nothingFound(id, if direction == forward: "fixtures" else: "results"))
  else:
    var seen: HashSet[ClubId]
    office.showDay(display, DayWish(date: day.get, competition: some(id), canChangeDate: true),
                   seen)

proc showTables(archive: CompetitionArchive; id: CompetitionId) =
  ## As long as nobody was put in, all lines have the same team.
  template tables: untyped = archive.campaign(id).tables
  let isDrawn = tables.len > 0 and tables[0].lines.len > 1 and
    tables[0].lines[0].club != tables[0].lines[1].club
  if isDrawn: archive.office.showTables(archive.display, id, none(ClubId))
  else: archive.display.tell(nothingFound(id, "tables"))

proc showClubs(archive: CompetitionArchive; id: CompetitionId; kind: ClubTableKind) =
  ## The clubs are looked at in the order in which the game has them, which decides between equals.
  let world = archive.world
  var competitors: seq[Competitor]
  for club in world.game.clubs.ids:
    if club in archive.campaign(id).entrants:
      competitors.add Competitor(club: club, crowds: world.clubAnnals[club].season.records.crowds)
  archive.front.showClubTable(id, kind, world.game.rankClubs(kind, competitors))

proc showTopic(archive: CompetitionArchive; id: CompetitionId; topic: CompetitionTopic) =
  ## Show what a button leads to.
  template finals: CompetitionId = archive.world.game.finalStageOf(id).get(id)
  case topic
  of nextFixtures: archive.showMatches(id, forward)
  of lastResults: archive.showMatches(id, backward)
  of wholeDraw: archive.office.fixtures.showDraw(id)
  of tables: archive.showTables(id)
  of seededTeams: archive.showSeeds(id)
  of europeanPlaces: archive.showEuropeanPlaces
  of automaticQualifiers: archive.tellQualifiers(finals)
  of earlierWinners: archive.showFinals(finals)
  of playerTables: archive.front.openPlayerTables(id)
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

proc connectCompetitions*(doors: Doors; world: World; display: Display; front: FrontOffice;
                          forgetsDutchDraw = false) =
  ## Let the doors lead to the pages of competitions and to their tables.
  let office = world.newCompetitionOffice(display, doors)
  let archive = CompetitionArchive(display: display, office: office, front: front,
                                   forgetsDutchDraw: forgetsDutchDraw)
  let house {.cursor.} = doors # which owns what follows, not the other way around
  doors.openCompetition = proc (competition: CompetitionId) =
    inc house.openCompetitions
    archive.showCompetition(competition)
    dec house.openCompetitions
  doors.openTable = proc (competition: CompetitionId; team: Option[ClubId]) =
    office.showTables(display, competition, team)
