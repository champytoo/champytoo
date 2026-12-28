## A bug of the original that is fixed while it runs.

import original_saves/[addresses, original_memory]
import computer, processor

const
  nameCount = 0xA06068'u32.listed
  widenNameNumber = 0x1BA6B'u32
  widenSize = 3 ## bytes of the instruction there

proc widenName(computer: Computer) =
  ## Look up a name by its whole number. The original takes the number as signed, so that names from
  ## 32768 on turned into other texts or none when a save was restored. The number for "not found"
  ## stays negative.
  let number = computer.processor[ax]
  let isKnown = number < computer.memory.read(nameCount, uint32)
  computer.processor[edx] = if isKnown or number < 0x8000: number else: number or 0xFFFF0000'u32
  computer.processor[eip] = computer.processor[eip] + widenSize

proc keepNames*(computer: Computer) = computer.onReaching(widenNameNumber, widenName)
  ## Fix it. For a comparison that needs the original as it is there is an option.
