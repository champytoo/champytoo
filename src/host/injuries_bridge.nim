## Injuries, in the place of the original's routine.

import std/options
import ../original_saves/[guest_memory, live_game, live_random]
import ../sim/[games, injuring, injuries]
import completion_bridge, computer, partial_game, processor, stand_ins

const
  injureAt* = 0x65420'u32
  chance = -1 ## instead of the number of an injury

proc write*(memory: GuestMemory; exchange: Exchange) =
  ## Let somebody become as good as an injured player was.
  var player: Player
  memory.refresh(exchange.player, player)
  player.ability = exchange.ability
  memory.writePlayer(exchange.player, player)

func readAccident(registers: Registers): Accident =
  ## `edx` is the area, or from 2 on the least number of days, `ebx` the injury, and `ecx` says if
  ## it was in a match, or how many more days it can last.
  let number = int(cast[int8](registers[ebx] and 0xFF))
  let area = int(registers[edx] and 0xFF)
  let more = int(registers[ecx] and 0xFF)
  let isPlanned = area > ord(high(Area))
  if number != chance: result.injury = some(Injury(number))
  if isPlanned: result.days = some((area, more)) else: result.isInMatch = more != 0
  result.area = if area == 0: lowerHalf else: upperHalf

proc injure*(memory: GuestMemory; partial: PartialGame; id: PlayerId;
             accident: Accident): Option[Exchange] =
  ## Let a player have an accident. What has to be known for it gets into the partial game.
  partial.refreshFacts
  partial.refresh(id)
  var player = partial.game.players[id]
  partial.refresh(player.club.get)
  partial.refreshLeader(player.club.get)
  var random = memory.readRandom
  result = partial.game.injure(id, player, accident, memory.readOthers, random)
  memory.writePlayer(id, player)
  if result.isSome: memory.write(result.get)
  memory.writeRandom(random)

proc injurePlayers*(computer: Computer) =
  ## Take over from now on. `eax` is the player.
  let partial = computer.memory.newPartialGame
  computer.standInFor(injureAt, proc (computer: Computer; registers: Registers): int32 =
    let player = PlayerId(registers.readShort(eax))
    discard computer.memory.injure(partial, player, registers.readAccident))
