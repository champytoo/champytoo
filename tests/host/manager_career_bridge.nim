## The page of what a manager has done, in the place of the original's.

import play/managers/manager_career
import original_saves/[addresses, game_reader, original_memory]
import sim/[bugs, lists]
import ui/display
import computer, manager_careers, processor, stand_ins

const
  showCareerAt* = 0x4DF34'u32
  openManagers = 0xA44962'u32.listed ## how many of these pages are open

proc countPage(memory: OriginalMemory; step: int) =
  memory.write(openManagers, uint8(int(memory.read(openManagers, uint8)) + step))

proc showManagers*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take over the page.
  computer.standInFor(showCareerAt, proc (computer: Computer; registers: Registers) =
    let manager = ManagerId(registers.readShort(eax))
    computer.memory.countPage(1)
    display.showManagerCareer(computer.memory.readGame, manager, computer.readCareer(manager),
                              writesWrongPlaces = wrongPlaceEndings in keptBugs)
    computer.memory.countPage(-1))
