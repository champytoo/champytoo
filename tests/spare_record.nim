## The record behind the last player of the original.

import original_saves/[original_memory, player_reader]
import host/live_players
import sim/games

proc clearSpareRecord*(memory: OriginalMemory) =
  ## The original takes the skills of a new manager from the record behind the last player. What is
  ## left there from earlier is not in a world.
  let (place, size) = PlayerId(memory.countPlayers).placeOf
  zeroMem(memory.place(place, size), size)

template withClearSpareRecord*(memory: OriginalMemory; isWanted: bool; action: untyped) =
  ## Do something while that record is empty. Afterwards what was there is back, as it can be a
  ## player who was made up for a match.
  let (place, size) = PlayerId(memory.countPlayers).placeOf
  let before = memory.readBytes(place, size)
  if isWanted: memory.clearSpareRecord
  action
  if isWanted: memory.writeBytes(place, before)
