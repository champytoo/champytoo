## The menu that leads to the lists of transfers and to the search for players.

import ../mode/transfers
import ../sim/teams
import ../ui/[bars, display, notices, transfers as pages]
import ../world/worlds
import doors, front_office

proc searchForTeam(office: FrontOffice; page: TransferPage) =
  ## Show the search for players, or the shortlist, of a team that a person leads.
  if not office.game.hasLeader:
    office.display.tell(needsManager)
    return
  let team = office.chooseOwnTeam
  if team.isSome: office.doors.openSearch(team.get, isShortlist = page == shortlist)

proc showTransferMenu*(office: FrontOffice) =
  ## Show the menu, and what the player chooses from it, until they leave.
  let (world, display) = (office.world, office.display)
  while true:
    display.show(transferMenuPage(display.lettering, world.game))
    let number = display.ask
    if number == doneTarget: return
    let page = TransferPage.clicked(number)
    case page
    of playerSearch, shortlist: office.searchForTeam(page)
    of latestTransfers: display.showLatestTransfers(world.game, world.transfers)
    of britishTransfers .. releasedPlayers:
      display.showMonths(world.game, world.transfers, page, office.keepsWrongYear)
