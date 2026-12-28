## The files that belong to no game: the names of the slots, and the best managers.

import std/options
import io/texts
import original_saves/[addresses, original_memory, slot_names]
import ui/start_menu
import computer, disk

const
  slotNamesFile = "gamess16.idx"
  slotNamesAt = 0x8BC770'u32.listed
  managersFile = "hiscores.bin"
  managersAt = 0x1CF4E8'u32.listed
  managersSize = 0x1338

func unusedName*(slot: SlotNumber): string = "Unused Game #" & $slot

func nameAt(slot: int): Address = slotNamesAt + Address((slot - 1) * slotNameSize)

proc readSlotName*(memory: OriginalMemory; slot: int): string =
  memory.readText(nameAt(slot)).decode

proc writeSlotName*(memory: OriginalMemory; slot: SlotNumber; name: string) =
  memory.writeBytes(nameAt(slot), name.encode & "\0")

proc saveSlotNames*(computer: Computer) =
  const size = slotNameSize * SlotNumber.high
  computer.disk.replaceWritten(slotNamesFile, computer.memory.readBytes(slotNamesAt, size))

proc restoreSlotNames*(computer: Computer) =
  ## The names that the player gave the slots, or those of empty ones the first time.
  if computer.disk.findPath(slotNamesFile).isNone:
    for slot in SlotNumber.low .. SlotNumber.high:
      computer.memory.writeSlotName(slot, slot.unusedName)
    computer.saveSlotNames
  let path = computer.disk.findPath(slotNamesFile).get
  computer.memory.writeBytes(slotNamesAt, readFile(path))

proc restoreBestManagers*(computer: Computer) =
  ## Those of the last game, or at first the ones who came with the program.
  computer.memory.writeBytes(managersAt, readFile(computer.disk.findPath(managersFile).get))

proc saveBestManagers*(computer: Computer) =
  computer.disk.replaceWritten(managersFile, computer.memory.readBytes(managersAt, managersSize))
