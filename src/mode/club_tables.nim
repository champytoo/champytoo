## Show the clubs of a competition in order of their form or of their crowds.

import ../sim/[club_tables, lists]
import ../ui/[bars, club_tables as pages, display]
import front_office

proc showClubTable*(office: FrontOffice; competition: CompetitionId; kind: ClubTableKind;
                    rows: seq[ClubTableRow]) =
  ## Show a table until the player leaves it.
  if rows.len == 0:
    office.display.tell(emptyClubTable(competition))
    return
  let count = (rows.len + rowsPerPage - 1) div rowsPerPage
  var shown = 1
  while true:
    office.display.show(clubTablePage(office.display.lettering, office.readGame, competition, kind,
                                      rows, shown, count, office.writesWrongPlaces))
    var number = office.display.ask
    while number == previousTarget and shown == 1 or number == nextTarget and shown == count:
      number = office.display.ask
    if number == doneTarget: return
    elif number == previousTarget: dec shown
    elif number == nextTarget: inc shown
