## The pages on which people deal with players, in the place of the original's.

import ../mode/own_player
import ../sim/games
import ../ui/display
import computer, guest_memory, layout, original_office, processor, stand_ins

const
  decideAboutPlayerAt* = 0x7D4A4'u32
  isDealing = 0xA4495D'u32.listed ## whether one of these pages is open

proc showDeals*(computer: Computer; display: Display) =
  ## Take over all of them.
  computer.standInFor(decideAboutPlayerAt, proc (computer: Computer;
                                                 registers: Registers): int32 =
    computer.memory.write(isDealing, 1'u8)
    display.decideAboutPlayer(computer.newTransferOffice, PlayerId(registers.readShort(eax)))
    computer.memory.write(isDealing, 0'u8))
