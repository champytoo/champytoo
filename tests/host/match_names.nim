## The names of people as numbers in the original's list of all names. So it keeps them wherever it
## remembers somebody, such as in the reports of matches.

import original_saves/[game_reader, original_memory]
import sim/matches/contests
import computer, processor

const
  numberOfName = 0x1B888'u32 ## for the address of its text, and its kind
  (firstNameKind, familyNameKind) = (3, 4)

type NameNumbers = tuple[first, family: int32]

proc findNameNumbers*(computer: Computer; player: PlayerId): NameNumbers =
  ## The numbers of a player's names. Whoever keeps them has 16 bits for each.
  proc numberOf(text: Address; kind: int): int32 =
    int32(cast[int16](computer.call(numberOfName, {eax: int(text), edx: kind}) and 0xFFFF))
  let names = computer.memory.nameAddresses(player)
  (numberOf(names.first, firstNameKind), numberOf(names.family, familyNameKind))
