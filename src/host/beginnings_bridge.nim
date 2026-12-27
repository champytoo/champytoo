## What a player is like when he comes into the game, in the place of the original's routine.

import std/options
import ../sim/[beginnings, games]
import completion_bridge, computer, guest_memory, injuries_bridge, layout, live_game, live_random,
    partial_game, processor, stand_ins

const
  beginAt* = 0x4AD28'u32
  findLevelAt = 0x8A9A0'u32 ## how good he is taken to be by clubs that want to buy
  releaseAt = 0x88528'u32
  playersAt = 0x1F3DE0'u32.listed
  playerSize = 0x168
  levelAt = 0x22'u32

proc refreshFor(partial: PartialGame; memory: GuestMemory; id: PlayerId): Player =
  ## All that has to be known about a player who comes, with his names.
  partial.refreshFacts
  result = memory.readPlayer(id)
  let club = result.club.get
  partial.refresh(club)
  partial.refreshLeader(club)
  for nation in [result.nation, partial.game.clubs[club].nation]:
    if nation.isSome: partial.refresh(nation.get)

proc findLevel(computer: Computer; id: PlayerId) =
  let level = computer.call(findLevelAt, {eax: int(id)})
  computer.memory.write(playersAt + Address(int(id) * playerSize) + levelAt, int16(level))

proc beginPlayer(computer: Computer; partial: PartialGame; id: PlayerId; isNewcomer: bool) =
  let memory = computer.memory
  template game: untyped = partial.game
  var player = partial.refreshFor(memory, id)
  var random = memory.readRandom
  game.beginLevels(player, isNewcomer, random)
  memory.writePlayer(id, player)
  computer.findLevel(id)
  game.beginCondition(player, isNewcomer, random)
  let exchange = game.beginHealth(id, player, memory.readOthers, random)
  if exchange.isSome: memory.write(exchange.get)
  memory.writeHabits(id, game.beginForm(player, random))
  memory.writePlayer(id, player)
  memory.writeRandom(random)
  let wayOut = game.findWayOut(player)
  if wayOut.isSome: computer.call(releaseAt, {eax: int(id), edx: int(wayOut.get)})

proc beginPlayers*(computer: Computer) =
  ## Take over from now on. `eax` is the player; `edx` says if he comes for somebody who retired.
  let partial = computer.memory.newPartialGame
  computer.standInFor(beginAt, proc (computer: Computer; registers: Registers): int32 =
    computer.beginPlayer(partial, PlayerId(registers.readShort(eax)),
                         isNewcomer = (registers[edx] and 0xFF) != 0))
