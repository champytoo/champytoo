## Chance. All of it comes from one row of numbers, which looks random but always goes on the same
## way from the same state. So a game that is played again from the same moment goes the same way.
##
## A rule that needs luck gets the generator as an argument and draws from it; how many numbers it
## draws, and in what order, is a part of the rule.

type Random* = object
  state*: uint32

const
  factor = 0x41C64E6D'u32
  increment = 0x3039'u32

func below*(random: var Random; limit: Positive): int =
  ## The next random number, from 0 to one less than `limit`.
  random.state = random.state * factor + increment
  int(random.state shr 16 and 0x7FFF) mod limit

func isOneIn*(random: var Random; limit: Positive): bool = random.below(limit) == 0
  ## Did something happen that happens once in so many times?

func swing*(random: var Random; limit: Positive): int =
  ## A number between `-limit` and `limit`, both left out, that is mostly near 0.
  let up = random.below(limit)
  up - random.below(limit)

func upTo*(random: var Random; limit: int): int =
  ## A number from 0 to just before a limit, which can be below 0. For 0 nothing is drawn.
  if limit == 0: 0
  elif limit < 0: -random.below(-limit)
  else: random.below(limit)
