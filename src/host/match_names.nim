## The names of the players in the reports of a match, as numbers in the original's list of names.

import std/options
import ../sim/contests
import computer, layout, live_game, live_match, processor

const
  numberOfName = 0x1B888'u32 ## for the address of its text, and its kind
  (firstNameKind, familyNameKind) = (3, 4)

proc findNameNumbers*(computer: Computer; player: PlayerId): tuple[first, family: int32] =
  ## The numbers of a player's names. Whoever keeps them has 16 bits for each.
  proc numberOf(text: Address; kind: int): int32 =
    int32(cast[int16](computer.call(numberOfName, {eax: int(text), edx: kind}) and 0xFFFF))
  let (first, family) = computer.memory.nameAddresses(player)
  (numberOf(first, firstNameKind), numberOf(family, familyNameKind))

proc writeNameNumbers*(computer: Computer; contest: Contest) =
  ## Note who wears each shirt, so that a report knows it when he is long gone.
  for side, team in contest.match.teams:
    for shirt in 1 .. contest.lastShirt:
      let wearer = team.appearances[shirt].wearer
      if wearer.isNone: continue
      let (first, family) = computer.findNameNumbers(wearer.get)
      computer.memory.writeNames(side, shirt, first, family)
