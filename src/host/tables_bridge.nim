## The page of a table, in the place of the original's.

import std/options
import ../mode/[competition_office, competition_tables]
import ../ui/display
import computer, original_competition_office, processor, stand_ins

const tablePageAt* = 0x68750'u32

proc showTablePages*(computer: Computer; display: Display) =
  ## Take over from now on.
  let office = computer.newCompetitionOffice
  computer.standInFor(tablePageAt, proc (computer: Computer; registers: Registers): int32 =
    let club = registers.readShort(edx)
    office.showTables(display, CompetitionId(registers.readByte(eax)),
                      if club < 0: none(ClubId) else: some(ClubId(club))))
