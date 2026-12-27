## Saving the game, in the place of the original's routines.

import ../ui/[display, notices]
import computer, guest_memory, history_files, layout, live_game, processor, slot_index,
    slot_storage, stand_ins

const
  saveAt* = 0x45B48'u32
  savedAt* = 0x45CEC'u32 ## where the original is when all files are written
  saveBestManagersAt = 0x366AC'u32
  today = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  lastSaved = [0xA44974'u32.listed, 0xA44968'u32.listed, 0xA44967'u32.listed]

type Occasion* = enum
  ## Why the game is saved.
  silently, wanted, fourWeeksLater, beforeStatistics, afterStatistics

proc noteSaved*(memory: GuestMemory) =
  ## The next reminder comes four weeks from now.
  for i, place in lastSaved: memory.write(place, memory.read(today[i], uint8))

func about(text: string): Message = Message(heading: gameName, title: "Save Game", text: text)

proc isMeant(display: Display; occasion: Occasion): bool =
  ## Ask the player if need be.
  case occasion
  of silently, wanted: result = true
  of fourWeeksLater:
    result = display.confirm(about("It is now four weeks since you last saved the game data. " &
      ">Save game now ?"))
  of beforeStatistics:
    result = display.confirm(about("The computer is now going to update some in-game stats. " &
      "This may take a few minutes depending on the speed of your computer. >Save game now ?"))
  of afterStatistics:
    display.tell(about("The in-game stats have now been updated. The computer is now " &
      "going to save the game data."))
    result = true

proc saveSilently*(computer: Computer) =
  ## Save the game in its slot.
  computer.saveSlotNames
  computer.saveSlot(computer.memory.readSlot)
  computer.memory.noteSaved
  computer.pass(savedAt)

proc save*(computer: Computer; display: Display; occasion: Occasion) =
  ## The same with what the player is asked and told, if the player wants it.
  if not display.isMeant(occasion): return
  if occasion != silently:
    let name = computer.memory.readSlotName(computer.memory.readSlot)
    display.showBusy(Message(heading: "Accessing Hard Disk", isLine: true,
                             text: "Saving <" & name & "> data"))
  computer.saveSilently

proc saveGames*(computer: Computer; display: Display) =
  ## Take over from now on. `al` is the occasion.
  computer.keepHistories
  computer.standInFor(saveBestManagersAt, proc (computer: Computer; registers: Registers): int32 =
    computer.saveBestManagers)
  computer.standInFor(saveAt, proc (computer: Computer; registers: Registers): int32 =
    computer.save(display, Occasion(registers[eax] and 0xFF)))
