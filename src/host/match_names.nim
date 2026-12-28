## The names of people as numbers in the original's list of all names. So it keeps them wherever it
## remembers somebody, such as in the reports of matches.

import std/options
import ../original_saves/[layout, live_game, live_match]
import ../sim/contests
import computer, processor

const
  numberOfName = 0x1B888'u32 ## for the address of its text, and its kind
  (firstNameKind, familyNameKind) = (3, 4)

type NameNumbers = tuple[first, family: int32]

proc findNumbers(computer: Computer; names: tuple[first, family: Address]): NameNumbers =
  ## The numbers of two names with their texts. Whoever keeps them has 16 bits for each.
  proc numberOf(text: Address; kind: int): int32 =
    int32(cast[int16](computer.call(numberOfName, {eax: int(text), edx: kind}) and 0xFFFF))
  (numberOf(names.first, firstNameKind), numberOf(names.family, familyNameKind))

proc findNameNumbers*(computer: Computer; player: PlayerId): NameNumbers =
  ## The numbers of a player's names.
  computer.findNumbers(computer.memory.nameAddresses(player))

proc findNameNumbers*(computer: Computer; manager: ManagerId): NameNumbers =
  computer.findNumbers(computer.memory.nameAddresses(manager))

proc writeNameNumbers*(computer: Computer; contest: Contest) =
  ## Note who wears each shirt, so that a report knows it when he is long gone.
  for side, team in contest.match.teams:
    for shirt in 1 .. contest.lastShirt:
      let wearer = team.appearances[shirt].wearer
      if wearer.isNone: continue
      let (first, family) = computer.findNameNumbers(wearer.get)
      computer.memory.writeNames(side, shirt, first, family)
