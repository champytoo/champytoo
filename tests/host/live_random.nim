## The random numbers of the running original. The rules of the port draw from them too, as long as
## both decide what happens in the game.

import original_saves/[addresses, original_memory, random_reader]
import sim/random
export random_reader

const randomPlace*: MemoryPlace = (stateAt, sizeof(uint32))

proc writeRandom*(memory: OriginalMemory; random: Random) = memory.write(stateAt, random.state)
