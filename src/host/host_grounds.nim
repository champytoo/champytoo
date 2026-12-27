## The grounds of a great competition of countries, in the place of the original's.

import ../sim/[grounds, games]
import computer, guest_memory, layout, live_game, processor, stand_ins

const
  chooseAt* = 0x40410'u32
  listAt = 0x97F690'u32.listed

proc chooseHostGrounds*(computer: Computer) =
  ## Take over from now on.
  computer.standInFor(chooseAt, proc (computer: Computer; registers: Registers): int32 =
    let memory = computer.memory
    let grounds = memory.readGame.chooseHostGrounds(CompetitionId(registers[eax] and 0xFF))
    for i, ground in grounds: memory.write(listAt + uint32(2 * i), int16(ground)))
