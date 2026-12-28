## The calendar of the season and what belongs to it, straight from the world.

import ../mode/[fixture_office, page_turning, team_choice]
import ../sim/[grounds, team_kinds, teams]
import ../ui/[display, draw_page, list_pages, page]
import ../world/[bookkeeping, worlds]
import doors

type OwnFixtureOffice = ref object of FixtureOffice
  world: World
  display: Display
  doors: Doors

proc newFixtureOffice*(world: World; display: Display; doors: Doors): FixtureOffice =
  OwnFixtureOffice(world: world, display: display, doors: doors, fixturesOn: world.fixturesOn,
                   leagueDays: world.leagueDays)

method game(office: OwnFixtureOffice): lent Game = office.world.game

# The game is the world's own, so nothing about it can be out of date.

method lookAgain(office: OwnFixtureOffice) = discard

method refresh(office: OwnFixtureOffice; teams: openArray[ClubId]) = discard

method refreshGrounds(office: OwnFixtureOffice) = discard

method readRandom(office: OwnFixtureOffice): Random = office.world.random

method storeRandom(office: OwnFixtureOffice; random: Random) = office.world.random = random

method addFixture(office: OwnFixtureOffice; fixture: Fixture) = office.world.calendar.add fixture

method changeFixture(office: OwnFixtureOffice; fixture: Fixture) =
  office.world.calendar.change(fixture)

method removeFixture(office: OwnFixtureOffice; fixture: Fixture) =
  office.world.calendar.remove(fixture.date, fixture.place)

method orderFixtures(office: OwnFixtureOffice; date: Date; order: seq[int]) =
  office.world.calendar.order(date, order)

method moveRound(office: OwnFixtureOffice; competition: CompetitionId; round: int; home: ClubId) =
  office.world.game.moveRound(competition, round, home)

method noteLastMatch(office: OwnFixtureOffice; competition: CompetitionId; date: Date) =
  office.world.game.competitions[competition].lastMatch = some(date)

method readProgress(office: OwnFixtureOffice; team: ClubId; competition: CompetitionId): Progress =
  office.world.clubAnnals[team].season.progressIn(competition)

method storeProgress(office: OwnFixtureOffice; team: ClubId; competition: CompetitionId;
                     progress: Progress) =
  office.world.clubAnnals[team].season.note(competition, progress)

method payPrize(office: OwnFixtureOffice; team: ClubId; competition: CompetitionId; round: int) =
  office.doors.payPrize(team, competition, round)

method showDraw(office: OwnFixtureOffice; competition: CompetitionId) =
  let (world, display) = (office.world, office.display)
  let ties = world.campaigns[competition].ties
  display.browse(ties.len.countPages, proc (pages: Pages): Page =
    drawPage(display.lettering, world.game, competition, ties, pages))

method listOwnTeams(office: OwnFixtureOffice): seq[ClubId] =
  result = @[]
  for team in office.world.game.clubs.ids:
    if office.world.game.isLedByHuman(team): result.add team

method findPlace(office: OwnFixtureOffice; team: ClubId; competition: CompetitionId):
    Option[TablePlace] =
  let found = office.world.campaigns[competition].findPlace(team)
  if found.isSome:
    some(TablePlace(group: found.get.group, place: found.get.place))
  else: none(TablePlace)

method isInRound(office: OwnFixtureOffice; team: ClubId; competition: CompetitionId): bool =
  let world = office.world
  world.campaigns[competition].hasInRound(team, world.game.competitions[competition])

method showTable(office: OwnFixtureOffice; competition: CompetitionId) =
  office.doors.openTable(competition, none(ClubId))

method showReport(office: OwnFixtureOffice; report: int) =
  office.doors.openReport(office.world.reports[report - 1])

method chooseOpponent(office: OwnFixtureOffice; team: ClubId): Option[ClubId] =
  template game: untyped = office.world.game
  office.display.chooseTeam(game, TeamRequest(
    kind: representedTeams, limit: if game.isNational(team): onlyNational else: onlyClubs,
    excluded: some(team))).team

method storeCancelled(office: OwnFixtureOffice; team: ClubId; count: int) =
  office.world.game.clubs[team].cancelledFriendlies = count
