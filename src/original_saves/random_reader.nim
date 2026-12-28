## The original's generator of random numbers, from which the comparisons with it draw too.

import ../sim/random
import addresses, original_memory

const stateAt* = 0xF6ED8'u32.listed

func readRandom*(memory: OriginalMemory): Random =
  ## The generator as it is now.
  Random(state: memory.read(stateAt, uint32))
