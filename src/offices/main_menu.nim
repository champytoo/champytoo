## Show the front menu before each day, until the player goes on.

import std/[options, times]
import ../mode/team_choice
import ../sim/[boards, finances, team_kinds, teams]
import ../ui/[bars, board_news, display, main_menu, notices]
import ../world/[guests, worlds]
import competition_menus, doors, front_office, manager_menu, options_menu, transfer_menu

const patience = initDuration(seconds = 5) ## that the menu has if nobody leads a team

proc showSquads(office: FrontOffice) =
  ## Show one team after the other. The list opens with the kind of teams that it showed last.
  var kind = representedTeams
  while true:
    let choice = office.display.chooseTeam(office.game, TeamRequest(kind: kind))
    if choice.team.isNone: return
    kind = choice.kind
    office.doors.openSquad(choice.team.get)

proc showBoard(office: FrontOffice) =
  ## Show what the board or the association thinks of a person. It has nothing to say while they are
  ## on holiday.
  template game: untyped = office.game
  if not game.hasLeader:
    office.display.tell(needsManager)
    return
  let choice = office.chooseOwnTeam
  if choice.isNone or not game.isLedByHuman(choice.get): return
  let team = choice.get
  let finances = game.findFinances(team, game.clubs[team].lastMonth.balance)
  office.display.tell(game.tellOpinion(team, finances, office.overflowsTrust))

proc clearDesk(office: FrontOffice) =
  ## Forget what earlier pages have left: players who were made up, and offers to managers.
  office.world.sendGuestsAway
  office.game.offeredClub = none(ClubId)
  if office.beforeMenu != nil: office.beforeMenu()

proc openMenu(office: FrontOffice) =
  ## Show the menu, and what is chosen from it, until the player goes on.
  while true:
    office.clearDesk
    office.display.show(mainMenuPage(office.display.lettering, office.game))
    let hasTime = office.game.hasLeader
    let answer = office.display.askFor(if hasTime: none(Duration) else: some(patience))
    if answer.isNone:
      office.save(isSilent = true)
      return
    if answer.get == doneTarget: continue # the Enter key, though there is no such button
    case MainItem.clicked(answer.get)
    of goOnItem: return
    of competitionsItem: office.showCompetitions
    of squadsItem: office.showSquads
    of managersItem: office.showManagers
    of transfersItem: office.showTransferMenu
    of boardItem: office.showBoard
    of optionsItem: office.showOptions

proc showMainMenu*(office: FrontOffice) =
  ## Show the menu until the player goes on to the next day.
  var isDone = false
  while not isDone:
    office.doors.untilBack(proc () =
      office.openMenu
      isDone = true)
  office.game.lastTurn = office.game.today
