## Show the clubs of a competition in order of their form or of their crowds.

import ../sim/[club_tables, lists]
import ../ui/[club_tables as pages, display, list_pages, page]
import front_office, page_turning

proc showClubTable*(office: FrontOffice; competition: CompetitionId; kind: ClubTableKind;
                    rows: seq[ClubTableRow]) =
  ## Show a table until the player leaves it.
  let display = office.display
  if rows.len == 0: display.tell(emptyClubTable(competition))
  else:
    display.browse(rows.len.countPages, proc (pages: Pages): Page =
      clubTablePage(display.lettering, office.readGame, competition, kind, rows, pages,
                    office.writesWrongPlaces))
