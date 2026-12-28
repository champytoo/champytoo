## The files with the past of everybody, and the reports of matches. The original has one item at a
## time in memory.

import std/options
import original_saves/[addresses, original_memory, stored_games]
import sim/games
import computer, disk, processor, slot_storage, stand_ins
export HistoryFile, historySizes

const
  places: array[HistoryFile, Address] = [0xA42B1C'u32, 0xA433C8, 0x19DB78, 0x9FAD40]
  loadRoutines: array[HistoryFile, Address] = [0x3BDF4'u32, 0x3BF80, 0x3C65C, 0x3C804]
  saveRoutines: array[HistoryFile, Address] = [0x3BE70'u32, 0x3BFFC, 0x3C6E8, 0x3C880]

proc openItem(computer: Computer; file: HistoryFile; registers: Registers): DiskFile =
  ## The file at the place of an item. `eax` is the slot, `edx` the number of the item.
  result = computer.disk.open(file.nameIn(int(registers[eax] and 0xFF)), changing).get
  discard result.seek(registers.readShort(edx) * historySizes[file].size, fromStart)

proc keepHistory(computer: Computer; file: HistoryFile) =
  let (place, size) = (places[file].listed, historySizes[file].size)
  computer.standInFor(loadRoutines[file], proc (computer: Computer; registers: Registers) =
    let stored = computer.openItem(file, registers)
    computer.memory.writeBytes(place, stored.read(size))
    stored.close)
  computer.standInFor(saveRoutines[file], proc (computer: Computer; registers: Registers) =
    let stored = computer.openItem(file, registers)
    stored.write(computer.memory.readBytes(place, size))
    stored.close)

proc keepHistories*(computer: Computer) =
  ## Load and save what somebody did from now on.
  for file in HistoryFile: computer.keepHistory(file)
