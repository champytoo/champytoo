## What the database does not know of the players, made up in the place of the original's routine.

import ../original_saves/[guest_memory, live_game, live_random]
import ../sim/[completion, games, profiles]
import computer, partial_game, processor, stand_ins

const completeAt* = 0x49138'u32

proc readOthers*(memory: GuestMemory): Others =
  ## All players, each read when he is looked at.
  Others(count: memory.countPlayers,
         look: proc (id: PlayerId): Profile = memory.readProfile(id))

proc complete*(memory: GuestMemory; partial: PartialGame; id: PlayerId) =
  ## Make up what is not known of a player. What has to be known for it gets into the partial game.
  partial.refreshFacts
  partial.refresh(id)
  partial.refresh(partial.game.players[id].nation.get)
  partial.refresh(partial.game.players[id].club.get)
  var random = memory.readRandom
  memory.writePlayer(id, partial.game.complete(id, memory.readOthers, random))
  memory.writeRandom(random)

proc completePlayers*(computer: Computer) =
  ## Take over from now on. `eax` is the player.
  let partial = computer.memory.newPartialGame
  computer.standInFor(completeAt, proc (computer: Computer; registers: Registers): int32 =
    computer.memory.complete(partial, PlayerId(registers.readShort(eax))))
