## Let the player look at who is best in a competition.

import ../sim/[best_players, games]
import ../ui/[bars, best_players as pages, display, list_pages, page]
import front_office, page_turning

type SeasonBook* = proc (competition: CompetitionId): tuple[seasons: seq[PlayerSeason], tooFew: int]
    {.gcsafe.}
  ## What everybody has done in a competition this season, and how many games are too few there for
  ## an average rating.

proc showPlayerTable*(office: FrontOffice; competition: CompetitionId; table: PlayerTable;
                      findSeasons: SeasonBook) =
  ## Show one of the tables until the player leaves it.
  let (seasons, tooFew) = findSeasons(competition)
  let rows = seasons.rank(table, tooFew)
  let display = office.display
  if rows.len == 0: display.tell(office.readGame.emptyPlayerTable(competition))
  else:
    display.browse(rows.len.countPages, proc (pages: Pages): Page =
      playerTablePage(display.lettering, office.readGame, competition, table, rows, pages,
                      office.writesWrongPlaces))

proc showPlayerTables*(office: FrontOffice; competition: CompetitionId; findSeasons: SeasonBook) =
  ## Let the player choose tables until they have seen enough.
  while true:
    office.display.show(playerTablesMenu(office.display.lettering, office.readGame, competition))
    let number = office.display.ask
    if number == doneTarget: return
    office.showPlayerTable(competition, PlayerTable.clicked(number), findSeasons)
