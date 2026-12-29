## What the database does not know of the players, made up in the place of the original's routine.

import original_saves/original_memory
import sim/[bugs, games]
import sim/start/[missing_facts, profiles]
import computer, live_game, live_random, partial_game, processor, stand_ins

const completeAt* = 0x49138'u32

proc readOthers*(memory: OriginalMemory): Others =
  ## All players, each read when he is looked at.
  Others(count: memory.countPlayers,
         look: proc (id: PlayerId): Profile = memory.readProfile(id))

proc complete*(memory: OriginalMemory; partial: PartialGame; id: PlayerId) =
  ## Make up what is not known of a player. What has to be known for it gets into the partial game.
  partial.refreshFacts
  partial.refresh(id)
  partial.refresh(partial.game.players[id].nation.get)
  partial.refresh(partial.game.players[id].club.get)
  var random = memory.readRandom
  memory.writePlayer(id, partial.game.complete(id, memory.readOthers, pageBugs, random))
  memory.writeRandom(random)

proc completePlayers*(computer: Computer) =
  ## Take over from now on. `eax` is the player.
  let partial = computer.memory.newPartialGame
  computer.standInFor(completeAt, proc (computer: Computer; registers: Registers) =
    computer.memory.complete(partial, PlayerId(registers.readShort(eax))))
