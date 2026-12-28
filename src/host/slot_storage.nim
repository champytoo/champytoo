## The files of the original's saved games, in the folder that it writes to.

import std/options
import ../original_saves/stored_games
import computer, disk

proc saveSlot*(computer: Computer; slot: int) =
  ## Write all files but those with the past, which are changed while the game goes on.
  computer.memory.store(proc (file, contents: string) =
    computer.disk.replaceWritten(file.nameIn(slot), contents))

proc restoreSlot*(computer: Computer; slot: int) =
  ## Read them all again.
  computer.memory.restore(proc (file: string): string =
    computer.disk.readWritten(file.nameIn(slot)))

proc isSlotUsed*(computer: Computer; slot: int): bool =
  computer.disk.findPath(factsFile.nameIn(slot)).isSome

proc deleteSlot*(computer: Computer; slot: int) =
  ## The same files.
  for file in listStoredFiles(): discard computer.disk.delete(file.nameIn(slot))
