## Saving the game, in the place of the original's routines.

import io/meanings
import mode/save_questions
import original_saves/[addresses, original_memory]
import ui/[display, notices]
import computer, history_files, live_game, processor, slot_index, slot_storage, stand_ins
export save_questions

const
  saveAt* = 0x45B48'u32
  savedAt* = 0x45CEC'u32 ## where the original is when all files are written
  saveBestManagersAt = 0x366AC'u32
  today = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  lastSaved = [0xA44974'u32.listed, 0xA44968'u32.listed, 0xA44967'u32.listed]

proc noteSaved*(memory: OriginalMemory) =
  ## The next reminder comes four weeks from now.
  for i, place in lastSaved: memory.write(place, memory.read(today[i], uint8))

proc saveSilently*(computer: Computer) =
  ## Save the game in its slot.
  computer.saveSlotNames
  computer.saveSlot(computer.memory.readSlot)
  computer.memory.noteSaved
  computer.pass(savedAt)

proc save*(computer: Computer; display: Display; occasion: Occasion) =
  ## The same with what the player is asked and told, if the player wants it.
  if not display.isSavingMeant(occasion): return
  if occasion != silently:
    display.showBusy(tellSaving(computer.memory.readSlotName(computer.memory.readSlot)))
  computer.saveSilently

proc saveGames*(computer: Computer; display: Display) =
  ## Take over from now on. `al` is the occasion.
  computer.keepHistories
  computer.standInFor(saveBestManagersAt, proc (computer: Computer; registers: Registers) =
    computer.saveBestManagers)
  computer.standInFor(saveAt, proc (computer: Computer; registers: Registers) =
    computer.save(display, registers.readByte(eax).meaning(Occasion)))
