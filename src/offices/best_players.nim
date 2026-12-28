## Let the player look at who is best in a competition.

import ../mode/page_turning
import ../sim/best_players
import ../ui/[bars, best_players as pages, display, list_pages, page]
import ../world/[season_records, worlds]
import front_office

proc showPlayerTable(office: FrontOffice; competition: CompetitionId; table: PlayerTable) =
  ## Show one of the tables until the player leaves it. After that nobody is marked any more as one
  ## of the best of a squad.
  let (world, display) = (office.world, office.display)
  for player in world.game.players.items.mitems: player.isMarked = false
  let rows = world.readSeasons(competition).rank(table, world.countTooFew(competition))
  if rows.len == 0: display.tell(world.game.emptyPlayerTable(competition))
  else:
    display.browse(rows.len.countPages, proc (pages: Pages): Page =
      playerTablePage(display.lettering, world.game, competition, table, rows, pages,
                      office.writesWrongPlaces))

proc showPlayerTables*(office: FrontOffice; competition: CompetitionId) =
  ## Let the player choose tables until they have seen enough.
  while true:
    office.display.show(playerTablesMenu(office.display.lettering, office.game, competition))
    let number = office.display.ask
    if number == doneTarget: return
    office.showPlayerTable(competition, PlayerTable.clicked(number))
