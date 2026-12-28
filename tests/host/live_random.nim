## The random numbers of the running original. The rules of the port draw from them too, as long as
## both decide what happens in the game.

import original_saves/[original_memory, random_reader]
import sim/random
export random_reader

proc writeRandom*(memory: OriginalMemory; random: Random) = memory.write(stateAt, random.state)
