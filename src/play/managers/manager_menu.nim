## Let the people who play look at their careers, join, resign, go on holiday or retire.

import std/options
import ../../sim/teams
import ../../sim/managers/manager_tables
import ../../ui/[bars, display, languages, main_menu, menu, names, notices]
import ../../world/[jobs, worlds]
import ../menus/menus
import manager_choice, manager_tables, new_managers, resignation

proc offerHoliday(menus: Menus; team: ClubId) =
  ## Let the computer lead a team while its manager is away, or no longer.
  template game: untyped = menus.game
  let manager = game.clubs[team].manager.get
  let human = game.managers[manager].human.get
  let isAway = game.humans[human].isOnHoliday
  let question = if isAway: tr"Return from your holiday and resume control ?"
                 else: tr("Go away on holiday and leave the computer in control until you " &
                         "return ?")
  let name = game.managers[manager].fullName
  let heading = if name == "": " " else: name # without any, it would be from a team
  if menus.display.confirm(Message(heading: heading, title: tr"Manager Holiday", text: question)):
    game.humans[human].isOnHoliday = not isAway

proc offerRetirement(menus: Menus) =
  ## Let a person stop playing, and leave their team if they have one.
  template game: untyped = menus.game
  let chosen = menus.display.chooseManager(game)
  if chosen.isNone: return
  let manager = chosen.get
  let team = if game.managers[manager].club.isSome: game.managers[manager].club
             else: game.managers[manager].nationalTeam
  var question = Message(title: game.managers[manager].fullName)
  if team.isSome:
    question.team = team.get
    question.text = tr("Resign as manager of {team} and retire from life in CM2 ?",
                       team = game.clubs[team.get].englishLongName)
  else:
    question.heading = gameName
    question.text = tr"Retire as a manager in CM9798 ?"
  if not menus.display.confirm(question): return
  if team.isSome: menus.resign(team.get, isRetiring = true)
  menus.world.retire(manager)

proc handle(menus: Menus; item: ManagersItem) =
  ## Do what a button of the menu is for.
  template game: untyped = menus.game
  case item
  of reputationsItem: menus.showManagerTable(byReputation)
  of pointsItem: menus.showManagerTable(byPoints)
  of jobNewsItem: menus.showManagerTable(byDanger)
  of addItem: menus.addManagers
  of resignItem, holidayItem:
    if not game.hasLeader(orOnHoliday = true): menus.display.tell(needsManager())
    else:
      let team = menus.chooseOwnTeam
      if team.isNone: discard
      elif item == resignItem: menus.resign(team.get)
      else: menus.offerHoliday(team.get)
  of retireItem:
    if game.humans.len == 0: menus.display.tell(needsManager())
    else: menus.offerRetirement
  of hallOfFameItem: menus.showHallOfFame

proc showManagers*(menus: Menus) =
  ## Show the menu until the player leaves it.
  while true:
    menus.display.show(menuPage(menus.display.lettering, menus.game, managersMenu()))
    let number = menus.display.ask
    if number == doneTarget: return
    menus.handle(ManagersItem.clicked(number))
