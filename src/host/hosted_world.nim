## All of the game that the original has in progress, to compare it with one of the port's.

import ../original_saves/[live_facts, live_world, stored_games]
import ../world/worlds
import computer, disk

proc readWorld*(computer: Computer): World =
  ## The game as it is now.
  let memory = computer.memory
  var histories: Histories
  for file, contents in histories.mpairs:
    contents = computer.disk.readWritten(file.nameIn(memory.readSlot))
  memory.readWorld(histories)
