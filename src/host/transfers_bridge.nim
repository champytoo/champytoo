## The pages of transfers, in the place of the original's.

import std/options
import ../mode/transfers
import ../sim/[games, team_kinds, transfers]
import ../ui/display
import computer, guest_memory, layout, live_game, processor, stand_ins

const
  showMenuAt* = 0x12194'u32
  showMonthsAt* = 0x8EA00'u32
  showLatestAt* = 0x8F570'u32
  showTeamAt* = 0x8FC54'u32
  showSearchAt = 0x903C0'u32 ## of a team in `eax`; with 1 in `edx`, its shortlist
  chooseTeam = 0x753A0'u32
  countManagers = 0x7A258'u32
  showNoManager = 0x15EB0'u32 ## a page that says that nobody plays
  anything = -1

proc searchForTeam(computer: Computer; page: TransferPage) =
  ## Show the search for players, or the shortlist, of a team that a person leads.
  if int16(computer.call(countManagers, {eax: anything, edx: anything, ebx: 0}) and 0xFFFF) == 0:
    computer.call(showNoManager, noRegisters)
    return
  computer.memory.write(textPlace, uint8(ord(humanTeams)))
  let team = computer.call(chooseTeam, {eax: int(textPlace), edx: anything, ebx: anything})
  if team >= 0: computer.call(showSearchAt, {eax: int(team), edx: ord(page == shortlist)})

proc showMenu(computer: Computer; display: Display) =
  ## Show the menu, and what the player chooses from it, until he leaves.
  while true:
    let page = display.chooseTransferPage(computer.memory.readGame)
    if page.isNone: return
    case page.get
    of playerSearch, shortlist: computer.searchForTeam(page.get)
    of latestTransfers: computer.call(showLatestAt, noRegisters)
    of britishTransfers .. releasedPlayers:
      computer.call(showMonthsAt, {eax: ord(page.get)})

proc showTransfers*(computer: Computer; display: Display; keepsWrongYear: bool) =
  ## Take over the menu of transfers and the lists.
  template takeOver(listing: Address; action: untyped) =
    computer.standInFor(listing, proc (computer: Computer; registers {.inject.}: Registers): int32 =
      action
      0)
  template game: Game = computer.memory.readGame
  template transfers: seq[Transfer] = computer.memory.readTransfers
  takeOver(showMenuAt): computer.showMenu(display)
  takeOver(showLatestAt): display.showLatestTransfers(game, transfers)
  takeOver(showMonthsAt):
    display.showMonths(game, transfers, MonthlyList(registers[eax] and 0xFF), keepsWrongYear)
  takeOver(showTeamAt):
    display.showTeamTransfers(game, transfers, ClubId(registers[eax] and 0xFFFF))
