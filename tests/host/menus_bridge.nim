## The front menus, in the place of the original's.

import std/options
import mode/[competition_menus, main_menu, manager_menu, new_managers,
    options as options_menu]
import original_saves/[addresses, game_reader]
import sim/[bugs, lists]
import ui/display
import computer, original_front_office, processor, stand_ins

const
  mainMenuAt* = 0x106F4'u32
  competitionsAt* = 0x109D8'u32
  managersAt* = 0x11DD8'u32
  optionsAt* = 0x12568'u32
  managerChoiceAt* = 0x4DD34'u32
  addingManagersAt* = 0x4663C'u32
  escape = 0x13A34'u32 ## the player has pressed the key while the front menu was open
  nobody = -1

proc showMenus*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take over the front menu, the menus that it leads to, and the choice of a manager.
  let office = computer.newFrontOffice(display)
  office.writesWrongPlaces = wrongPlaceEndings in keptBugs
  office.overflowsTrust = overflowingTrust in keptBugs
  office.lacksSpace = noSpaceForManagers in keptBugs
  template takeOver(listing: Address; action: untyped) =
    computer.standInFor(listing, proc (computer: Computer; registers: Registers): int32 =
      action
      0)
  takeOver(mainMenuAt): office.showMainMenu
  takeOver(competitionsAt): office.showCompetitions
  takeOver(managersAt): office.showManagers
  takeOver(optionsAt): office.showOptions
  takeOver(addingManagersAt): office.addManagers
  computer.standInFor(managerChoiceAt, proc (computer: Computer; registers: Registers): int32 =
    int32(display.chooseManager(computer.memory.readGame).get(ManagerId(nobody))))
  computer.onReaching(escape, recall)
