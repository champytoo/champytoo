## What the original remembers around its front menu.

import original_saves/original_memory
import sim/games
import controls, layout, live_game

const
  isMenuOpenAt = 0xA44966'u32.listed
  offeredClubAt = 0xA3AF76'u32.listed
  openPagesAt = 0xA4495D'u32.listed ## of one more kind than `readPageCounts` tells of
  today = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  lastTurn = [0xA4496B'u32.listed, 0xA44969'u32.listed, 0xA4496D'u32.listed]
  nobody = -1'i16

proc clearDesk*(memory: OriginalMemory) =
  ## The front menu opens: no other page is open, and no club waits for its new manager.
  memory.write(isMenuOpenAt, 1'u8)
  memory.write(offeredClubAt, nobody)
  memory.write(openPagesAt, 0'u8)
  memory.writePageCounts(PageCounts.default)

proc noteTurn*(memory: OriginalMemory) =
  ## The front menu closes, and the player goes on from today.
  for i, place in lastTurn: memory.write(place, memory.read(today[i], uint8))
  memory.write(isMenuOpenAt, 0'u8)

proc storeRetirement*(memory: OriginalMemory; game: Game; free: HumanId) =
  ## Keep the managers of a game in which the person with the number `free` has stopped.
  for id, manager in game.managers: memory.writeManager(id, manager)
  memory.removeHuman(free)
