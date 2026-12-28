## The original's generator of random numbers. The port draws from it too, as long as both decide
## what happens in the game.

import ../sim/random
import guest_memory, layout

const stateAt* = 0xF6ED8'u32.listed

const randomPlace*: MemoryPlace = (stateAt, sizeof(uint32))

func readRandom*(memory: GuestMemory): Random =
  ## The generator as it is now. What is drawn from it counts only after `writeRandom`.
  Random(state: memory.read(stateAt, uint32))

proc writeRandom*(memory: GuestMemory; random: Random) = memory.write(stateAt, random.state)
