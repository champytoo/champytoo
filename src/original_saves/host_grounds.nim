## The grounds of a great competition of countries, in the original's memory.

import ../sim/lists
import guest_memory, layout

const listAt = 0x97F690'u32.listed

proc writeHostGrounds*(memory: GuestMemory; grounds: seq[ClubId]) =
  for i, ground in grounds: memory.write(listAt + uint32(2 * i), int16(ground))

func readHostGrounds*(memory: GuestMemory): seq[ClubId] =
  ## All ten places, where a smaller tournament uses only the first.
  const mostGrounds = 10
  result = @[]
  for i in 0 ..< mostGrounds: result.add ClubId(memory.read(listAt + uint32(2 * i), int16))
