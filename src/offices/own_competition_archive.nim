## What the pages about a competition show, straight from the world.

import ../mode/[club_tables as club_pages, competition_info, competition_office,
                competition_tables, front_office]
import ../sim/[club_tables, european_places]
import ../ui/[display, page]
import ../world/worlds
import doors, own_competition_office, own_place_office

type OwnCompetitionArchive = ref object of CompetitionArchive
  world: World
  display: Display
  doors: Doors
  office: CompetitionOffice ## for the tables
  front: FrontOffice ## for those of players and clubs

proc newCompetitionArchive*(world: World; display: Display; doors: Doors;
                            office: CompetitionOffice; front: FrontOffice): CompetitionArchive =
  OwnCompetitionArchive(world: world, display: display, doors: doors, office: office,
                        front: front, fixtures: office.fixtures)

template campaign(archive: OwnCompetitionArchive; id: CompetitionId): Campaign =
  archive.world.campaigns[id]

method readGame(archive: OwnCompetitionArchive): Game = archive.world.game

method photoOf(archive: OwnCompetitionArchive; id: CompetitionId): Photo =
  Photo(file: archive.campaign(id).photo, isAlwaysShown: true)

method countOpen(archive: OwnCompetitionArchive; isOneMore: bool) =
  archive.doors.openCompetitions += (if isOneMore: 1 else: -1)

method readTies(archive: OwnCompetitionArchive; id: CompetitionId): seq[Tie] =
  archive.campaign(id).ties

method readSeeds(archive: OwnCompetitionArchive; id: CompetitionId): seq[Seed] =
  archive.campaign(id).seeds

method readFinals(archive: OwnCompetitionArchive; id: CompetitionId): seq[PastFinal] =
  archive.campaign(id).finals

method readCountries(archive: OwnCompetitionArchive): seq[EuropeanCountry] =
  archive.world.readRanking

method hasTables(archive: OwnCompetitionArchive; id: CompetitionId): bool =
  ## As long as nobody was put in, all lines have the same team.
  template tables: untyped = archive.campaign(id).tables
  tables.len > 0 and tables[0].lines.len > 1 and tables[0].lines[0].club != tables[0].lines[1].club

method showTables(archive: OwnCompetitionArchive; id: CompetitionId) =
  archive.office.showTables(archive.display, id, none(ClubId))

method showPlayers(archive: OwnCompetitionArchive; id: CompetitionId) =
  archive.front.openPlayerTables(id)

method showClubs(archive: OwnCompetitionArchive; id: CompetitionId; kind: ClubTableKind) =
  ## The clubs are looked at in the order in which the game has them, which decides between equals.
  template world: untyped = archive.world
  var competitors: seq[Competitor]
  for club in world.game.clubs.ids:
    if club in archive.campaign(id).entrants:
      competitors.add Competitor(club: club, crowds: world.clubAnnals[club].season.records.crowds)
  archive.front.showClubTable(id, kind, world.game.rankClubs(kind, competitors))

proc connectCompetitions*(doors: Doors; world: World; display: Display; front: FrontOffice;
                          forgetsDutchDraw = false) =
  ## Let the doors lead to the pages of competitions and to their tables.
  let office = world.newCompetitionOffice(display, doors)
  let archive = world.newCompetitionArchive(display, doors, office, front)
  archive.forgetsDutchDraw = forgetsDutchDraw
  doors.openCompetition = proc (competition: CompetitionId) =
    archive.showCompetition(display, competition)
  doors.openTable = proc (competition: CompetitionId; team: Option[ClubId]) =
    office.showTables(display, competition, team)
