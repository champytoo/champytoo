## The tables of clubs, in the place of the original's.

import ../mode/[club_tables as pages, front_office]
import ../original_saves/[live_game, live_records, live_tables]
import ../sim/[club_tables, games]
import ../ui/display
import computer, fixes, original_front_office, processor, stand_ins

const clubTablesAt* = 0x799F0'u32

func listCompetitors(computer: Computer; game: Game; competition: CompetitionId): seq[Competitor] =
  ## The clubs in a competition, in the order of the original's list of all clubs.
  let entrants = computer.memory.readEntrants(competition)
  for id in game.clubs.ids:
    if id in entrants:
      result.add Competitor(club: id, crowds: computer.memory.readCrowds(id))

proc showClubTables*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take this over from now on.
  let office = computer.newFrontOffice(display)
  office.writesWrongPlaces = wrongPlaceEndings in keptBugs
  computer.standInFor(clubTablesAt, proc (computer: Computer; registers: Registers): int32 =
    let competition = CompetitionId(registers.readShort(eax))
    let kind = ClubTableKind(registers.readShort(edx))
    let game = computer.memory.readGame
    let rows = game.rankClubs(kind, computer.listCompetitors(game, competition))
    office.showClubTable(competition, kind, rows))
