## Show who is the best manager, and who may lose their job.

import std/options
import ../sim/[games, manager_tables]
import ../ui/[bars, display, hall_of_fame, manager_tables, names]
import front_office

proc rankJobs(office: FrontOffice; game: Game): seq[TableRow] =
  let teams = game.listTeamsInNews
  var jobs: seq[Option[Job]]
  for team in teams:
    jobs.add(if game.clubs[team].manager.isSome: some(office.readJob(team)) else: none(Job))
  game.rankJobs(teams, jobs)

proc listRows(office: FrontOffice; game: Game; kind: ManagerTableKind): seq[TableRow] =
  case kind
  of byReputation, byPoints: game.rankManagers(kind)
  of byDanger: office.rankJobs(game)

func findHuman(game: Game; rows: seq[TableRow]; kind: ManagerTableKind): int =
  ## The first row that is about one of the people who play, or the first of all.
  for i, row in rows:
    if game.isHuman(row, kind): return i

proc showManagerTable*(office: FrontOffice; kind: ManagerTableKind) =
  ## Show a table, from the page with one of the people who play, until the player leaves it.
  let game = office.readGame
  let rows = office.listRows(game, kind)
  if rows.len == 0:
    office.display.tell(emptyTable(kind))
    return
  let count = (rows.len + rowsPerPage - 1) div rowsPerPage
  var shown = game.findHuman(rows, kind) div rowsPerPage + 1
  while true:
    office.display.show(managerTablePage(office.display.lettering, game, kind, rows, shown, count,
                                         office.writesWrongPlaces))
    var number = office.display.ask
    while number == previousTarget and shown == 1 or number == nextTarget and shown == count:
      number = office.display.ask
    if number == doneTarget: return
    elif number == previousTarget: dec shown
    elif number == nextTarget: inc shown

func listPeople(game: Game): seq[BestManager] =
  ## What the people who play have earned so far.
  for manager in game.managers.items:
    if manager.human.isSome:
      let club = if manager.club.isSome: game.clubs[manager.club.get].englishShortName
                 else: "No Club"
      result.add BestManager(name: manager.fullName, club: club, points: manager.points)

proc showHallOfFame*(office: FrontOffice) =
  ## Show the best managers of all games, with those of this one as they stand now.
  let game = office.readGame
  let best = office.readBestManagers.rankBest(game.listPeople)
  office.display.show(hallOfFamePage(office.display.lettering, game, best))
  discard office.display.ask
