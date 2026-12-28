## The names of the slots, which are in a file that belongs to no game.

import io/texts
import original_saves/[addresses, original_memory, slot_names]
import ui/start_menu
import computer, disk

const
  slotNamesFile = "gamess16.idx"
  slotNamesAt = 0x8BC770'u32.listed

func nameAt(slot: int): Address = slotNamesAt + Address((slot - 1) * slotNameSize)

proc readSlotName*(memory: OriginalMemory; slot: int): string =
  memory.readText(nameAt(slot)).decode

proc writeSlotName*(memory: OriginalMemory; slot: SlotNumber; name: string) =
  memory.writeBytes(nameAt(slot), name.encode & "\0")

proc saveSlotNames*(computer: Computer) =
  const size = slotNameSize * SlotNumber.high
  computer.disk.replaceWritten(slotNamesFile, computer.memory.readBytes(slotNamesAt, size))
