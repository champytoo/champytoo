## Show who is the best manager, and who may lose their job.

import std/options
import ../../sim/managers/manager_tables
import ../../ui/[bars, display, hall_of_fame, languages, manager_tables, names]
import ../../world/[game_store, worlds]
import ../menus/menus

func listRows(game: Game; kind: ManagerTableKind; overflowsTrust: bool): seq[TableRow] =
  case kind
  of byReputation, byPoints: game.rankManagers(kind)
  of byDanger: game.rankJobs(overflowsTrust)

func findHuman(game: Game; rows: seq[TableRow]; kind: ManagerTableKind): int =
  ## The first row that is about one of the people who play, or the first of all.
  for i, row in rows:
    if game.isHuman(row, kind): return i
  0

proc showManagerTable*(menus: Menus; kind: ManagerTableKind) =
  ## Show a table, from the page with one of the people who play, until the player leaves it.
  template game: untyped = menus.game
  let rows = game.listRows(kind, menus.overflowsTrust)
  if rows.len == 0:
    menus.display.tell(emptyTable(kind))
    return
  let count = (rows.len + rowsPerPage - 1) div rowsPerPage
  var shown = game.findHuman(rows, kind) div rowsPerPage + 1
  while true:
    menus.display.show(managerTablePage(menus.display.lettering, game, kind, rows, shown, count,
                                        menus.writesWrongPlaces))
    var number = menus.display.ask
    while number == previousTarget and shown == 1 or number == nextTarget and shown == count:
      number = menus.display.ask
    if number == doneTarget: return
    elif number == previousTarget: dec shown
    elif number == nextTarget: inc shown

func listPeople*(game: Game): seq[BestManager] =
  ## What the people who play have earned so far.
  result = @[]
  for manager in game.managers.items:
    if manager.human.isSome:
      let club = if manager.club.isSome: game.clubs[manager.club.get].englishShortName
                 else: tr"No Club"
      result.add BestManager(name: manager.fullName, club: club, points: manager.points)

proc showHallOfFame*(menus: Menus) =
  ## Show the best managers of all games, with those of this one as they stand now.
  template game: untyped = menus.game
  let best = menus.store.bestManagers.rankBest(game.listPeople)
  menus.display.show(hallOfFamePage(menus.display.lettering, game, best))
  discard menus.display.ask
