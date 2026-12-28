## Let the player look at who is best in a competition.

import ../../sim/competitions/best_players
import ../../ui/[bars, best_players as pages, display, list_pages, page]
import ../../world/[season_records, worlds]
import ../menus/menus
import ../page_turning

proc showPlayerTable(menus: Menus; competition: CompetitionId; table: PlayerTable) =
  ## Show one of the tables until the player leaves it. After that nobody is marked any more as one
  ## of the best of a squad.
  let (world, display) = (menus.world, menus.display)
  for player in world.game.players.items.mitems: player.isMarked = false
  let rows = world.readSeasons(competition).rank(table, world.countTooFew(competition))
  if rows.len == 0: display.tell(world.game.emptyPlayerTable(competition))
  else:
    display.browse(rows.len.countPages, proc (pages: Pages): Page =
      playerTablePage(display.lettering, world.game, competition, table, rows, pages,
                      menus.writesWrongPlaces))

proc showPlayerTables*(menus: Menus; competition: CompetitionId) =
  ## Let the player choose tables until they have seen enough.
  while true:
    menus.display.show(playerTablesMenu(menus.display.lettering, menus.game, competition))
    let number = menus.display.ask
    if number == doneTarget: return
    menus.showPlayerTable(competition, PlayerTable.clicked(number))
