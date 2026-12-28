## The page of a player, in the place of the original's.

import ../mode/player
import ../original_saves/[guest_memory, layout]
import ../sim/lists
import ../ui/display
import computer, fixes, original_backstage, processor, stand_ins

const
  showPlayerAt* = 0x5EC60'u32
  openPlayers = 0xA44963'u32.listed ## how many of these pages are open

proc countPage(memory: GuestMemory; step: int) =
  memory.write(openPlayers, uint8(int(memory.read(openPlayers, uint8)) + step))

proc showPlayers*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take over the page of a player.
  let backstage = computer.newBackstage
  computer.standInFor(showPlayerAt, proc (computer: Computer; registers: Registers): int32 =
    computer.memory.countPage(1)
    display.showPlayer(backstage, PlayerId(registers.readShort(eax)),
                       hidesWorstMood = namelessMood in keptBugs,
                       hasEmptyPage = emptyCareerPage in keptBugs)
    computer.memory.countPage(-1))
