## The menu that leads to the lists of transfers and to the search for players.

import ../../sim/teams
import ../../ui/[bars, display, notices, transfers as pages]
import ../../world/worlds
import ../transfers/transfers
import ../doors
import menus

proc searchForTeam(menus: Menus; page: TransferPage) =
  ## Show the search for players, or the shortlist, of a team that a person leads.
  if not menus.game.hasLeader:
    menus.display.tell(needsManager())
    return
  let team = menus.chooseOwnTeam
  if team.isSome: menus.doors.openSearch(team.get, isShortlist = page == shortlist)

proc showTransferMenu*(menus: Menus) =
  ## Show the menu, and what the player chooses from it, until they leave.
  let (world, display) = (menus.world, menus.display)
  while true:
    display.show(transferMenuPage(display.lettering, world.game))
    let number = display.ask
    if number == doneTarget: return
    let page = TransferPage.clicked(number)
    case page
    of playerSearch, shortlist: menus.searchForTeam(page)
    of latestTransfers: display.showLatestTransfers(world.game, world.transfers)
    of britishTransfers .. releasedPlayers:
      display.showMonths(world.game, world.transfers, page, menus.keepsWrongYear)
