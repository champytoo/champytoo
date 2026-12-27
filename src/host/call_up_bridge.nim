## The page on which a person calls up a player, in the place of the original's.

import ../mode/call_up
import ../sim/games
import computer, national_squads_bridge, processor, stand_ins

const callUpPageAt* = 0x4D038'u32

proc showCallUps*(computer: Computer; associations: LiveAssociations) =
  ## Take over the page.
  computer.standInFor(callUpPageAt, proc (computer: Computer; registers: Registers): int32 =
    associations.readTeams
    associations.showCallUp(PlayerId(registers.readShort(eax))))
