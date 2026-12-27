## Bytes that the original uses without having set them. There is then whatever was left on the
## stack, which the port cannot know. So that both can be compared, let there be what mostly is.

import std/options
import host/[computer, guest_memory, layout, live_game, live_match, processor]
import sim/matches
import sim/games except Player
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
  settingUpAt = 0xA44965'u32.listed
  frameSize = 0x110 + 6 * 4 ## with the registers that it saves
  places = [0x76, 0x92, 0xD8, 0xE4]
  usualAtStart = [0'i8, 60, 0, 0] ## when a game is created
  usualLater = [-81'i8, -81, 0, 0]
  # How good both teams are, and what follows a draw, for the made up result of a match that a team
  # cannot play. Only another way there, which nothing leads to, sets them. From `esp`.
  resultMadeUp = 0x53F89'u32
  strengthsAt: array[MatchSide, uint32] = [0x3548'u32, 0x3544]
  afterDrawAt = 0x3550'u32

proc setLevelGrowth(computer: Computer) =
  computer.memory.write(computer.processor[esp] + growthAt, 0'u8)

proc setFirstLuck(computer: Computer) =
  computer.memory.write(computer.processor[esp] + luckAt, 0'u16)

proc setCompletion(computer: Computer) =
  let memory = computer.memory
  let usual = if memory.read(settingUpAt, uint8) != 0: usualAtStart else: usualLater
  for i, place in places:
    memory.write(computer.processor[esp] - uint32(frameSize - place), usual[i])

proc setStrengths(computer: Computer) =
  let (memory, frame) = (computer.memory, computer.processor[esp])
  let (game, match) = (memory.readGame, memory.readMatch)
  for side, team in match.teams:
    memory.write(frame + strengthsAt[side], int16(game.clubs[team.club.get].standing div 10))
  let round = game.round(match.competition.get, match.round)
  memory.write(frame + afterDrawAt, uint8(ord(round.afterDraw)))

proc setForgotten*(port: Player) =
  ## From now on. The port needs less of it, as it has its own way to make up what is not known.
  port.computer.onReaching(levelBegun, setLevelGrowth)

proc setForgotten*(pair: Pair) =
  ## In both.
  for player in [pair.original, pair.port]: player.setForgotten
  pair.original.computer.onReaching(choiceBegun, setFirstLuck)
  pair.original.computer.onReaching(complete, setCompletion) # the port does this itself
  pair.original.computer.onReaching(resultMadeUp, setStrengths)
