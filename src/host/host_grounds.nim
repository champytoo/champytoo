## The grounds of a great competition of countries, in the place of the original's.

import ../sim/[grounds, games]
import computer, guest_memory, layout, live_game, processor, stand_ins

const
  chooseAt* = 0x40410'u32
  listAt = 0x97F690'u32.listed

proc writeHostGrounds*(memory: GuestMemory; grounds: seq[ClubId]) =
  for i, ground in grounds: memory.write(listAt + uint32(2 * i), int16(ground))

func readHostGrounds*(memory: GuestMemory): seq[ClubId] =
  ## All ten places, where a smaller tournament uses only the first.
  const mostGrounds = 10
  for i in 0 ..< mostGrounds: result.add ClubId(memory.read(listAt + uint32(2 * i), int16))

proc chooseHostGrounds*(computer: Computer) =
  ## Take over from now on.
  computer.standInFor(chooseAt, proc (computer: Computer; registers: Registers): int32 =
    let memory = computer.memory
    let id = CompetitionId(registers[eax] and 0xFF)
    memory.writeHostGrounds(memory.readGame.chooseHostGrounds(id)))
