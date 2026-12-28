## The files of the original's saved games, in the folder that it writes to.

import std/options
import io/bytes
import mode/game_shelf
import original_saves/[addresses, original_memory, stored_games]
import computer, disk

func nameIn*(file: HistoryFile; slot: int; program = sixteenMegabytes): string =
  ($file).nameIn(slot, program)

func listStoredFiles*(): seq[string] =
  ## The files without those with the past, which are changed while the game goes on.
  result = @[]
  for file in namesFile & otherFiles: result.add file.name

func addText(data: var string; text: string) =
  ## A text after its length.
  var length = newString(sizeof(int16))
  length.write(0, int16(text.len))
  data.add length & text

proc toFile(memory: OriginalMemory; parts: seq[StoredPart]): string =
  result = ""
  for part in parts:
    var start = part.start
    var count = 1
    if part.countSize > 0:
      count = int(memory.read(part.count, uint16)) # there are never more names than that
      result.add memory.readBytes(part.count, part.countSize)
    for _ in 1 .. count:
      for offset in part.texts:
        result.addText memory.readText(memory.read(start + Address(offset), Address))
      for offset in part.innerTexts: result.addText memory.readText(start + Address(offset))
      result.add memory.readBytes(start, part.size)
      start += Address(part.size)

proc store(memory: OriginalMemory; write: proc (file, contents: string) {.gcsafe.}) =
  ## Hand out what is to be written to each of these files.
  for file in namesFile & otherFiles: write(file.name, memory.toFile(file.parts))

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
