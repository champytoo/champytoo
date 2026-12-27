## The page of a team's tactics, in the place of the original's.

import ../mode/tactics
import ../sim/[lists, matches]
import ../ui/display
import computer, original_backstage, processor, stand_ins

const showTacticsAt = 0x6CBDC'u32

func readRequest(registers: Registers): TacticsRequest =
  ## The number of the team is in `eax`; `edx` is 1 for the away side, and `ebx` is not 0 before a
  ## shootout.
  TacticsRequest(team: ClubId(registers[eax] and 0xFFFF),
                 side: if (registers[edx] and 0xFF) == 0: homeSide else: awaySide,
                 isShootout: (registers[ebx] and 0xFF) != 0)

proc showTactics*(computer: Computer; display: Display) =
  ## Take over the page of tactics.
  let backstage = computer.newBackstage
  computer.standInFor(showTacticsAt, proc (computer: Computer; registers: Registers): int32 =
    display.showTactics(backstage, registers.readRequest))
