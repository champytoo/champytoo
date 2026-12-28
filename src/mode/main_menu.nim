## Show the front menu before each day, until the player goes on.

import std/[options, times]
import ../sim/[games, team_kinds, teams]
import ../ui/[bars, display, main_menu, notices]
import competition_menus, front_office, manager_menu
from options as options_menu import showOptions

const patience = initDuration(seconds = 5) ## that the menu has if nobody leads a team

proc showSquads(office: FrontOffice) =
  ## Show one team after the other.
  var kind = representedTeams
  while true:
    let team = office.chooseTeam(kind)
    if team.isNone: return
    office.openSquad(team.get)

proc showBoard(office: FrontOffice; game: Game) =
  if not game.hasLeader:
    office.display.tell(needsManager)
    return
  var kind = humanTeams
  let team = office.chooseTeam(kind)
  if team.isSome: office.openBoard(team.get)

proc openMenu(office: FrontOffice) =
  ## Show the menu, and what is chosen from it, until the player goes on.
  while true:
    office.clearDesk
    let game = office.readGame
    office.display.show(mainMenuPage(office.display.lettering, game))
    let answer = office.display.askFor(if game.hasLeader: none(Duration) else: some(patience))
    if answer.isNone:
      office.save(isSilent = true)
      return
    if answer.get == doneTarget: continue # the Enter key, though there is no such button
    case MainItem.clicked(answer.get)
    of goOnItem: return
    of competitionsItem: office.showCompetitions
    of squadsItem: office.showSquads
    of managersItem: office.showManagers
    of transfersItem: office.open(transfersPage)
    of boardItem: office.showBoard(game)
    of optionsItem: office.showOptions

proc showMainMenu*(office: FrontOffice) =
  ## Show the menu until the player goes on to the next day.
  var isDone = false
  while not isDone:
    office.untilRecalled(proc () =
      office.openMenu
      isDone = true)
  office.noteTurn
