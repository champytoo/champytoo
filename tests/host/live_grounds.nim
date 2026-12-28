## Changes to the grounds of a great competition of countries.

import original_saves/[host_grounds, original_memory]
import sim/lists
export host_grounds

proc writeHostGrounds*(memory: OriginalMemory; grounds: seq[ClubId]) =
  for i, ground in grounds: memory.write(listAt + uint32(2 * i), int16(ground))
