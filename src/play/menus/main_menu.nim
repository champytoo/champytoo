## Show the front menu before each day, until the player goes on.

import std/[options, times]
import ../../sim/teams
import ../../sim/clubs/finances
import ../../sim/managers/boards
import ../../sim/teams/team_kinds
import ../../ui/[bars, board_news, display, main_menu, notices]
import ../../world/[guests, worlds]
import ../managers/manager_menu
import ../teams/team_choice
import ../doors
import competition_menus, menus, options_menu, transfer_menu

const patience = initDuration(seconds = 5) ## that the menu has if nobody leads a team

proc showSquads(menus: Menus) =
  ## Show one team after the other. The list opens with the kind of teams that it showed last.
  var kind = representedTeams
  while true:
    let choice = menus.display.chooseTeam(menus.game, TeamRequest(kind: kind))
    if choice.team.isNone: return
    kind = choice.kind
    menus.doors.openSquad(choice.team.get)

proc showBoard(menus: Menus) =
  ## Show what the board or the association thinks of a person. It has nothing to say while they are
  ## on holiday.
  template game: untyped = menus.game
  if not game.hasLeader:
    menus.display.tell(needsManager())
    return
  let choice = menus.chooseOwnTeam
  if choice.isNone or not game.isLedByHuman(choice.get): return
  let team = choice.get
  let finances = game.findFinances(team, game.clubs[team].lastMonth.balance)
  menus.display.tell(game.tellOpinion(team, finances, menus.overflowsTrust))

proc clearDesk(menus: Menus) =
  ## Forget what earlier pages have left: players who were made up, and offers to managers.
  menus.world.sendGuestsAway
  menus.game.offeredClub = none(ClubId)
  if menus.beforeMenu != nil: menus.beforeMenu()

proc openMenu(menus: Menus) =
  ## Show the menu, and what is chosen from it, until the player goes on.
  while true:
    menus.clearDesk
    menus.display.show(mainMenuPage(menus.display.lettering, menus.game))
    let hasTime = menus.game.hasLeader
    let answer = menus.display.askFor(if hasTime: none(Duration) else: some(patience))
    if answer.isNone:
      menus.save(isSilent = true)
      return
    if answer.get == doneTarget: continue # the Enter key, though there is no such button
    case MainItem.clicked(answer.get)
    of goOnItem: return
    of competitionsItem: menus.showCompetitions
    of squadsItem: menus.showSquads
    of managersItem: menus.showManagers
    of transfersItem: menus.showTransferMenu
    of boardItem: menus.showBoard
    of optionsItem: menus.showOptions

proc showMainMenu*(menus: Menus) =
  ## Show the menu until the player goes on to the next day.
  var isDone = false
  while not isDone:
    menus.doors.untilBack(proc () =
      menus.openMenu
      isDone = true)
  menus.game.lastTurn = menus.game.today
