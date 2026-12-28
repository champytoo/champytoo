## The original's sorting of all players, done here.
##
## To choose whom to load, the original sorts some 19,000 players by ability and later back into the
## order of the file. In each pass it compares one record with every later one and swaps the two
## whenever they are the wrong way round. The order this gives to equals decides who is in the game,
## so the shortcut makes the same comparisons and swaps.

import original_saves/[addresses, original_memory]
import computer, processor

type
  PlayerRecord {.packed.} = object
    unknown0: array[5, uint8]
    ability: uint8
    fileOrder: int16
    unknown8: array[2, uint8]

const
  countAt = 0x16E8'u32 ## from `esp`
  abilityPass = 0x39EAA'u32
  abilityPassEnd = 0x39EE3'u32
  fileOrderPass = 0x3A329'u32
  fileOrderPassEnd = 0x3A364'u32

template sortPass(computer: Computer; passEnd: Address; isWrong: untyped) =
  ## Do one pass, for the record at `esi`: swap it with each later one for which `isWrong` holds.
  template cpu: untyped = computer.processor
  let count = computer.memory.read(cpu[esp] + countAt, int16).int
  let players = computer.memory.view(cpu[ebp], count, PlayerRecord)
  let first = int(cpu[esi])
  for later in first + 1 ..< count:
    template one: untyped {.inject.} = players[first]
    template other: untyped {.inject.} = players[later]
    if isWrong: swap(one, other)
  cpu[ecx] = uint32(count)
  cpu[edx] = uint32(count)
  cpu[edi] = uint32(count - 1)
  cpu[eip] = passEnd.listed

proc sortByAbility(computer: Computer) =
  computer.sortPass(abilityPassEnd, one.ability < other.ability)

proc sortByFileOrder(computer: Computer) =
  computer.sortPass(fileOrderPassEnd, one.fileOrder > other.fileOrder)

proc takeSortShortcuts*(computer: Computer) =
  computer.onReaching(abilityPass, sortByAbility)
  computer.onReaching(fileOrderPass, sortByFileOrder)
