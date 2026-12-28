## Compare all the memory of two computers that did the same thing in different ways.

import std/strutils
import original_saves/original_memory
import host/[computer, layout, processor]
import player

type Part* = tuple[address: Address, size: int] ## of memory, by listing address

const
  # What means nothing after the shortcuts through the table of names: texts in capitals, and which
  # of them was the last.
  capitalsScratch* = @[(0x8BF998'u32, 20 * 400), (0xA4497D'u32, 1)]

  stackEnd = 0xF6F1C'u32.listed ## the lowest address the stack may reach
  # The original's C library shares out memory from several regions, each with a list of free
  # blocks. A free block needs its first bytes for that list. Where the library looks first for the
  # next block, it notes for all regions and in each: that changes also when it takes one for a
  # moment and gives it back, such as for opening a file.
  firstLooksAt = (0xF6EE0'u32.listed, 8)
  looksAt = (0xC'u32, 12)
  firstRegion = 0xF6EDC'u32.listed
  nextAt = 8'u32
  freeBlocksAt = 0x20'u32
  blockHeadSize = 12'u32

proc clear(memory: OriginalMemory; address: Address; size: int) =
  if size > 0: zeroMem(memory.place(address, size), size)

proc clearFreeBlocks(memory: OriginalMemory) =
  ## Forget what was in memory that the program has given back.
  memory.clear(firstLooksAt[0], firstLooksAt[1])
  var region = memory.read(firstRegion, Address)
  while region != 0:
    let head = region + freeBlocksAt
    var free = memory.read(head + nextAt, Address)
    while free != head:
      memory.clear(free + blockHeadSize, int(memory.read(free, uint32) - blockHeadSize))
      free = memory.read(free + nextAt, Address)
    memory.clear(region + looksAt[0], looksAt[1])
    region = memory.read(region + nextAt, Address)

proc clearMeaningless(player: Player; scratch: seq[Part]; wholeStack: bool) =
  ## Forget also what routines have left below the stack pointer, or all that is on the stack.
  let memory = player.computer.memory
  for (address, size) in scratch: memory.clear(address.listed, size)
  memory.clearFreeBlocks
  let bottom = memory.read(stackEnd, Address)
  let top = if wholeStack: player.original.program.stack else: player.computer.processor[esp]
  memory.clear(bottom, int(top - bottom))

proc firstDifference*(one, other: Player; scratch: seq[Part] = @[]; wholeStack = false): string =
  ## The first listing address at which the memory differs, other than in `scratch`; "" if there is
  ## none.
  for player in [one, other]: player.clearMeaningless(scratch, wholeStack)
  let size = int(one.computer.memory.heapTop)
  let first = one.computer.memory.view(0, size, uint8)
  let second = other.computer.memory.view(0, size, uint8)
  if not equalMem(first, second, size):
    for address in 0 ..< size:
      if first[address] != second[address]: return Address(address).toListed.toHex
  ""
