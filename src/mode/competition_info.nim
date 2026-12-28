## Let the player look at all that there is to know about a competition.

import std/[options, sets]
import ../sim/[club_tables, competition_past, competition_ranks, cup_draws, european_places]
import ../ui/[bars, competition_info as pages, display, draw_page, list_pages, page, past_finals,
    two_columns]
import day_fixtures, fixture_office, page_turning

type CompetitionArchive* = ref object of RootObj
  ## Where all that is kept. `src/offices/` keeps it; in the tests the original can.
  fixtures*: FixtureOffice
  forgetsDutchDraw*: bool ## as the original did, see `isDrawn`

proc fail() {.noreturn.} = raise newException(CatchableError, "there is no archive")

method readGame*(archive: CompetitionArchive): Game {.base, gcsafe.} = fail()

method photoOf*(archive: CompetitionArchive; id: CompetitionId): Photo {.base, gcsafe.} =
  ## What is behind the pages of a competition.
  fail()

method countOpen*(archive: CompetitionArchive; isOneMore: bool) {.base, gcsafe.} =
  ## Keep how many pages about competitions are open, one behind the other.
  fail()

method readTies*(archive: CompetitionArchive; id: CompetitionId): seq[Tie] {.base, gcsafe.} =
  ## Who was drawn against whom for the present round.
  fail()

method readSeeds*(archive: CompetitionArchive; id: CompetitionId): seq[Seed] {.base, gcsafe.} =
  fail()

method readFinals*(archive: CompetitionArchive; id: CompetitionId): seq[PastFinal]
    {.base, gcsafe.} =
  ## How it ended in earlier years, the latest first.
  fail()

method readCountries*(archive: CompetitionArchive): seq[EuropeanCountry] {.base, gcsafe.} =
  ## All countries with places in the UEFA Cup, in the order of their ranks.
  fail()

method hasTables*(archive: CompetitionArchive; id: CompetitionId): bool {.base, gcsafe.} =
  ## Is it known who is in the tables of a competition?
  fail()

method showTables*(archive: CompetitionArchive; id: CompetitionId) {.base, gcsafe.} =
  ## Show them until the player leaves them. The same goes for those below.
  fail()

method showPlayers*(archive: CompetitionArchive; id: CompetitionId) {.base, gcsafe.} = fail()

method showClubs*(archive: CompetitionArchive; id: CompetitionId; kind: ClubTableKind)
    {.base, gcsafe.} = fail()

proc showDraw*(archive: CompetitionArchive; display: Display; id: CompetitionId) =
  let ties = archive.readTies(id)
  display.browse(ties.len.countPages, proc (pages: Pages): Page =
    drawPage(display.lettering, archive.readGame, id, ties, pages))

proc showSeeds*(archive: CompetitionArchive; display: Display; id: CompetitionId) =
  let seeds = archive.readSeeds(id)
  display.browse(seeds.countGroups, proc (pages: Pages): Page =
    seedsPage(display.lettering, archive.readGame, id, seeds, pages))

proc showEuropeanPlaces*(archive: CompetitionArchive; display: Display) =
  let countries = archive.readCountries
  display.browse(countries.len.countCountryPages, proc (pages: Pages): Page =
    europeanPlacesPage(display.lettering, archive.readGame, countries, pages))

proc showFinals*(archive: CompetitionArchive; display: Display; id: CompetitionId) =
  let finals = archive.readFinals(id)
  if finals.len == 0: display.tell(noPastFinals(id))
  else:
    display.browse(finals.len.countPages, proc (pages: Pages): Page =
      pastFinalsPage(display.lettering, archive.readGame, id, finals, pages))

proc tellQualifiers*(archive: CompetitionArchive; display: Display; id: CompetitionId) =
  let finals = archive.readFinals(id)
  let holder = if finals.len > 0: finals[0].winner else: none(ClubId)
  display.tell(archive.readGame.qualifiersNews(id, holder))

proc showMatches(archive: CompetitionArchive; display: Display; id: CompetitionId;
                 direction: Direction) =
  ## Show the next day with a match from today on, or the last one before today.
  let office = archive.fixtures
  office.lookAgain
  let day = office.findDay(id, direction)
  if day.isNone:
    display.tell(nothingFound(id, if direction == forward: "fixtures" else: "results"))
  else:
    var seen: HashSet[ClubId]
    office.showDay(display, DayWish(date: day.get, competition: some(id), canChangeDate: true),
                   seen)

proc showTopic(archive: CompetitionArchive; display: Display; id: CompetitionId;
               topic: CompetitionTopic) =
  ## Show what a button leads to.
  template finals: CompetitionId = archive.readGame.finalStageOf(id).get(id)
  case topic
  of nextFixtures: archive.showMatches(display, id, forward)
  of lastResults: archive.showMatches(display, id, backward)
  of wholeDraw: archive.showDraw(display, id)
  of tables:
    if archive.hasTables(id): archive.showTables(id)
    else: display.tell(nothingFound(id, "tables"))
  of seededTeams:
    if archive.readSeeds(id).len > 0: archive.showSeeds(display, id)
    else: display.tell(nothingFound(id, "seeded teams"))
  of europeanPlaces: archive.showEuropeanPlaces(display)
  of automaticQualifiers: archive.tellQualifiers(display, finals)
  of earlierWinners: archive.showFinals(display, finals)
  of playerTables: archive.showPlayers(id)
  of teamForm: archive.showClubs(id, byForm)
  of attendance: archive.showClubs(id, byCrowds)

proc showCompetition*(archive: CompetitionArchive; display: Display; id: CompetitionId) =
  ## Show the page about a competition until the player leaves it.
  archive.countOpen(isOneMore = true)
  while true:
    display.show(competitionPage(display.lettering, archive.readGame, id, archive.photoOf(id),
                                 teamsInDraw = 2 * archive.readTies(id).len,
                                 forgetsDutch = archive.forgetsDutchDraw))
    let number = display.ask
    if number == doneTarget: break
    archive.showTopic(display, id, CompetitionTopic.clicked(number))
  archive.countOpen(isOneMore = false)
