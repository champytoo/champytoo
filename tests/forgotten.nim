## Bytes that the original uses without having set them. There is then whatever was left on the
## stack, which the port cannot know. So that both can be compared, let there be what mostly is.

import original_saves/[addresses, original_memory]
import host/[computer, processor]
import pairs
from player import Player, computer

const
  levelBegun = 0x8A9A9'u32 ## where it works out how good a player is for a buyer
  # How much better somebody gets between 27 and 30, from `esp`.
  growthAt = 0x1C'u32
  # How much luck the first candidate for a team without a manager has, from `esp`.
  choiceBegun = 0x50E6B'u32
  luckAt = 0x14'u32
  complete = 0x49138'u32 ## where it makes up what is not known of a player
  # Where it finds that a team has too few players, and where it works out how good both teams are
  # for the result that it makes up then. It leaves that out, although it has the lines for it, and
  # takes what is on the stack.
  tooFewFound = [0x53C27'u32, 0x53C61]
  comparisonBegins = 0x53F04'u32
  settingUpAt = 0xA44965'u32.listed
  frameSize = 0x110 + 6 * 4 ## with the registers that it saves
  places = [0x76, 0x92, 0xD8, 0xE4]
  usualAtStart = [0'i8, 60, 0, 0] ## when a game is created
  usualLater = [-81'i8, -81, 0, 0]

proc setLevelGrowth(computer: Computer) =
  computer.memory.write(computer.processor[esp] + growthAt, 0'u8)

proc setFirstLuck(computer: Computer) =
  computer.memory.write(computer.processor[esp] + luckAt, 0'u16)

proc setCompletion(computer: Computer) =
  let memory = computer.memory
  let usual = if memory.read(settingUpAt, uint8) != 0: usualAtStart else: usualLater
  for i, place in places:
    memory.write(computer.processor[esp] - uint32(frameSize - place), usual[i])

proc compareTeams(computer: Computer) =
  let isNamed = (computer.processor[eax] and 0xFF) != 0
  if not isNamed: computer.processor[eip] = comparisonBegins.listed

proc setForgotten*(port: Player) =
  ## From now on. The port needs less of it, as it has its own way to make up what is not known.
  port.computer.onReaching(levelBegun, setLevelGrowth)

proc setForgottenOfOriginal*(original: Player) =
  ## The same for the original alone, which needs more of it.
  original.setForgotten
  original.computer.onReaching(choiceBegun, setFirstLuck)
  original.computer.onReaching(complete, setCompletion) # the port does this itself
  for place in tooFewFound: original.computer.onReaching(place, compareTeams)

proc setForgotten*(pair: Pair) =
  ## In both.
  pair.port.setForgotten
  if not pair.isAlone: pair.original.setForgottenOfOriginal
