## The front menus, in the place of the original's.

import std/options
import ../mode/[competition_menus, main_menu, manager_menu, options as options_menu]
import ../sim/lists
import ../ui/display
import computer, layout, live_game, original_front_office, processor, stand_ins

const
  mainMenuAt* = 0x106F4'u32
  competitionsAt* = 0x109D8'u32
  managersAt* = 0x11DD8'u32
  optionsAt* = 0x12568'u32
  managerChoiceAt* = 0x4DD34'u32
  escape = 0x13A34'u32 ## the player has pressed the key while the front menu was open
  nobody = -1

proc showMenus*(computer: Computer; display: Display) =
  ## Take over the front menu, the menus that it leads to, and the choice of a manager.
  let office = computer.newFrontOffice(display)
  template takeOver(listing: Address; action: untyped) =
    computer.standInFor(listing, proc (computer: Computer; registers: Registers): int32 =
      action
      0)
  takeOver(mainMenuAt): office.showMainMenu
  takeOver(competitionsAt): office.showCompetitions
  takeOver(managersAt): office.showManagers
  takeOver(optionsAt): office.showOptions
  computer.standInFor(managerChoiceAt, proc (computer: Computer; registers: Registers): int32 =
    int32(display.chooseManager(computer.memory.readGame).get(ManagerId(nobody))))
  computer.onReaching(escape, recall)
