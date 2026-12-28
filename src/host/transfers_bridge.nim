## The pages of transfers, in the place of the original's.

import ../mode/transfers
import ../original_saves/[layout, live_game]
import ../sim/[games, transfers]
import ../ui/display
import computer, original_front_office, processor, stand_ins

const
  showMenuAt* = 0x12194'u32
  showMonthsAt* = 0x8EA00'u32
  showLatestAt* = 0x8F570'u32
  showTeamAt* = 0x8FC54'u32

proc showTransfers*(computer: Computer; display: Display; keepsWrongYear: bool) =
  ## Take over the menu of transfers and the lists.
  template takeOver(listing: Address; action: untyped) =
    computer.standInFor(listing, proc (computer: Computer; registers {.inject.}: Registers): int32 =
      action
      0)
  template game: Game = computer.memory.readGame
  template transfers: seq[Transfer] = computer.memory.readTransfers
  let office = computer.newFrontOffice(display)
  office.keepsWrongYear = keepsWrongYear
  takeOver(showMenuAt): office.showTransferMenu
  takeOver(showLatestAt): display.showLatestTransfers(game, transfers)
  takeOver(showMonthsAt):
    display.showMonths(game, transfers, MonthlyList(registers[eax] and 0xFF), keepsWrongYear)
  takeOver(showTeamAt):
    display.showTeamTransfers(game, transfers, ClubId(registers[eax] and 0xFFFF))
