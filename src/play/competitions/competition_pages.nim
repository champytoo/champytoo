## The pages about a competition: its matches, its draw, its tables, and who is best in it.

import std/[math, options, sets]
import ../../sim/competitions/[competition_ranks, rounds, standings]
import ../../ui/[display, list_pages, notices, page, page_parts]
import ../../world/[record_books, worlds]
import ../doors
import ../matches/[arranging, fixtures]
import ../menus/menus
import european_places, organizer
import ../../ui/competition_info as pages
import ../../ui/competition_tables as pages

# --- Best players ---
# Let the player look at who is best in a competition.

proc showPlayerTable(menus: Menus; competition: CompetitionId; table: PlayerTable) =
  ## Show one of the tables until the player leaves it. In the original nobody has a star any more
  ## after that.
  let (world, display) = (menus.world, menus.display)
  if changedByLooking in menus.kept:
    for player in world.game.players.items.mitems: player.isMarked = false
  let rows = world.readSeasons(competition, menus.kept).rank(table, world.countTooFew(competition))
  if rows.len == 0: display.tell(world.game.emptyPlayerTable(competition))
  else:
    display.browse(rows.len.countPages, proc (pages: Pages): Page =
      playerTablePage(display.lettering, world.game, competition, table, rows, pages,
                      wrongPlaceEndings in menus.kept))

proc showPlayerTables*(menus: Menus; competition: CompetitionId) =
  ## Let the player choose tables until they have seen enough.
  while true:
    menus.display.show(playerTablesMenu(menus.display.lettering, menus.game, competition))
    let number = menus.display.ask
    if number == doneTarget: return
    menus.showPlayerTable(competition, PlayerTable.clicked(number))

# --- Club tables ---
# The clubs of a competition in order of their form or of their crowds.

func listCompetitors(world: World; id: CompetitionId): seq[Competitor] =
  ## The clubs are looked at in the order in which the game has them, which decides between equals.
  result = @[]
  for club in world.game.clubs.ids:
    if club in world.campaigns[id].entrants:
      result.add Competitor(club: club, crowds: world.clubAnnals[club].season.records.crowds)

proc showClubTable(world: World; display: Display; id: CompetitionId; kind: ClubTableKind;
                    writesWrongPlaces: bool) =
  ## Show a table until the player leaves it. `writesWrongPlaces` says `111st`, as the original did.
  let rows = world.game.rankClubs(kind, world.listCompetitors(id))
  if rows.len == 0: display.tell(emptyClubTable(id))
  else:
    display.browse(rows.len.countPages, proc (pages: Pages): Page =
      clubTablePage(display.lettering, world.game, id, kind, rows, pages, writesWrongPlaces))

# --- Competition tables ---
# Show the tables of a competition, and of the divisions above and below it.

func findPart(organizer: Organizer; parts: seq[TablePart]; competition: CompetitionId;
              club: Option[ClubId]): int =
  ## The part with a club, or the first of the competition.
  for number, part in parts:
    if part.competition != competition: continue
    if club.isNone: return number
    template table: untyped = organizer.tableOf(competition, part.group)
    for line in part.first ..< part.first + part.count:
      if table.lines[line].club == club.get: return number
  if club.isSome: organizer.findPart(parts, competition, none(ClubId)) else: 0

proc turn(organizer: Organizer; parts: seq[TablePart]; number, shown: int): Option[int] =
  ## The part that a button leads to, if there is one. The buttons of a controller go through all
  ## parts and around.
  if number in [previousTableTarget, nextTableTarget, otherPartTarget] and
      organizer.display.turning.isSome:
    let step = if organizer.display.turning == some(toNextPage): 1 else: -1
    return some(euclMod(shown + step, parts.len))
  case number
  of previousTableTarget: parts.previousTable(shown)
  of nextTableTarget: parts.nextTable(shown)
  of otherPartTarget: parts.otherPart(shown)
  else: some(shown)

proc showProgress(display: Display; game: Game; competition: CompetitionId; table: LeagueTable;
                  line: int) =
  display.show(progressPage(display.lettering, game, competition, table, table.lines[line]))
  while display.ask != doneTarget: discard

proc showTables*(organizer: Organizer; competition: CompetitionId; club: Option[ClubId]) =
  ## Show them from the one with a club on, until the player leaves them.
  template game: untyped = organizer.game
  let parts = game.listTableParts(competition, proc (id: CompetitionId; group: int): int =
    organizer.tableOf(id, group).lines.len)
  var shown = organizer.findPart(parts, competition, club)
  var record = overall
  let display = organizer.display
  while true:
    let part = parts[shown]
    let table = organizer.tableOf(part.competition, part.group)
    display.show(tablePage(display.lettering, game, parts, shown, table, record))
    var number = display.ask
    while organizer.turn(parts, number, shown).isNone: number = display.ask
    shown = organizer.turn(parts, number, shown).get
    if number == doneTarget: return
    elif number == printTarget: display.tell(noPrinter())
    elif number == recordTarget: record = record.next
    elif number in firstPlaceTarget ..< firstPlaceTarget + part.count:
      display.showProgress(game, part.competition, table, part.first + number - firstPlaceTarget)

# --- Page of a competition ---
# The page that leads to all others, and those of them that need little: its matches, its seeded
# teams, and how it ended in earlier years.

type CompetitionArchive = ref object
  organizer: Organizer
  menus: Menus ## for the tables of players and clubs
  forgetsDutchDraw: bool ## as the original did, see `isDrawn`

template world(archive: CompetitionArchive): World = archive.organizer.world

template display(archive: CompetitionArchive): Display = archive.organizer.display

template campaign(archive: CompetitionArchive; id: CompetitionId): Campaign =
  archive.world.campaigns[id]

proc showSeeds(archive: CompetitionArchive; id: CompetitionId) =
  let (world, display) = (archive.world, archive.display)
  let seeds = world.campaigns[id].seeds
  if seeds.len == 0: display.tell(nothingFound(id, noSeededTeams))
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

proc showMatches(archive: CompetitionArchive; id: CompetitionId; direction: SearchDirection) =
  ## Show the next day with a match from today on, or the last one before today.
  let (organizer, display) = (archive.organizer.planner, archive.display)
  let day = organizer.findDay(id, direction)
  if day.isNone:
    display.tell(nothingFound(id, if direction == forward: noFixtures else: noResults))
  else:
    var seen: HashSet[ClubId]
    organizer.showDay(DayWish(date: day.get, competition: some(id), canChangeDate: true),
                      seen)

proc showTables(archive: CompetitionArchive; id: CompetitionId) =
  ## As long as nobody was put in, all lines have the same team.
  template tables: untyped = archive.campaign(id).tables
  let isDrawn = tables.len > 0 and tables[0].lines.len > 1 and
    tables[0].lines[0].club != tables[0].lines[1].club
  if isDrawn: archive.organizer.showTables(id, none(ClubId))
  else: archive.display.tell(nothingFound(id, noTables))

proc showClubs(archive: CompetitionArchive; id: CompetitionId; kind: ClubTableKind) =
  archive.world.showClubTable(archive.display, id, kind, wrongPlaceEndings in archive.menus.kept)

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
  let organizer = world.newOrganizer(display, doors, menus.kept)
  let archive = CompetitionArchive(organizer: organizer, menus: menus,
                                   forgetsDutchDraw: forgetsDutchDraw)
  let house {.cursor.} = doors # which owns what follows, not the other way around
  doors.openCompetition = proc (competition: CompetitionId) =
    inc house.openCompetitions
    archive.showCompetition(competition)
    dec house.openCompetitions
  doors.openTable = proc (competition: CompetitionId; team: Option[ClubId]) =
    organizer.showTables(competition, team)
