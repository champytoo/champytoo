## The start of the program, in the place of the original's.

import mode/[new_game, start]
import sim/bugs
import ui/display
import computer, original_front_office, original_shelf, processor, stand_ins

const startAt* = 0x44C94'u32

proc showStart*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take over everything up to the first day of a game. `al` says that nobody plays.
  let office = computer.newFrontOffice(display)
  let shelf = computer.newShelf(keptBugs)
  computer.standInFor(startAt, proc (computer: Computer; registers: Registers): int32 =
    let rules = NewGameRules(isAutomatic: (registers[eax] and 0xFF) != 0,
                             warnsOfSpace: wrongSpaceMessage in keptBugs,
                             runsTitleTogether: joinedGameTitle in keptBugs)
    int32(office.showStart(shelf, rules)))
