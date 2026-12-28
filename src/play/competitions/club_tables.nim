## The clubs of a competition in order of their form or of their crowds.

import ../../sim/competitions/club_tables
import ../../ui/[club_tables as pages, display, list_pages, page]
import ../../world/worlds
import ../page_turning

func listCompetitors(world: World; id: CompetitionId): seq[Competitor] =
  ## The clubs are looked at in the order in which the game has them, which decides between equals.
  result = @[]
  for club in world.game.clubs.ids:
    if club in world.campaigns[id].entrants:
      result.add Competitor(club: club, crowds: world.clubAnnals[club].season.records.crowds)

proc showClubTable*(world: World; display: Display; id: CompetitionId; kind: ClubTableKind;
                    writesWrongPlaces: bool) =
  ## Show a table until the player leaves it. `writesWrongPlaces` says `111st`, as the original did.
  let rows = world.game.rankClubs(kind, world.listCompetitors(id))
  if rows.len == 0: display.tell(emptyClubTable(id))
  else:
    display.browse(rows.len.countPages, proc (pages: Pages): Page =
      clubTablePage(display.lettering, world.game, id, kind, rows, pages, writesWrongPlaces))
