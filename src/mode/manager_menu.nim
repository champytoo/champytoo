## Let the people who play look at their careers, join, resign, go on holiday or retire.

import std/[options, strutils]
import ../sim/[games, manager_tables, retirement, team_kinds, teams]
import ../ui/[bars, display, main_menu, manager_choice, menu, names, notices]
import front_office, manager_tables, new_managers, resignation

proc chooseManager*(display: Display; game: Game): Option[ManagerId] =
  ## Let one of the people who play say who they are. A single one is not asked.
  if game.humans.len == 0: return none(ManagerId)
  if game.humans.len == 1: return some(game.humans[HumanId(0)].manager)
  display.show(managerChoicePage(display.lettering, game))
  let number = display.ask
  if number == doneTarget: none(ManagerId) else: some(game.humans[HumanId(number)].manager)

proc chooseOwnTeam(office: FrontOffice): Option[ClubId] =
  ## Let a person choose the team that they manage.
  var kind = humanTeams
  office.chooseTeam(kind)

proc offerHoliday(office: FrontOffice; game: Game; team: ClubId) =
  ## Let the computer lead a team while its manager is away, or no longer.
  let manager = game.clubs[team].manager.get
  let human = game.managers[manager].human.get
  let isAway = game.humans[human].isOnHoliday
  let question = if isAway: "Return from your holiday and resume control ?"
                 else: "Go away on holiday and leave the computer in control until you return ?"
  let name = game.managers[manager].fullName
  let heading = if name == "": " " else: name # without any, it would be from a team
  if office.display.confirm(Message(heading: heading, title: "Manager Holiday", text: question)):
    office.storeHoliday(human, not isAway)

proc offerRetirement(office: FrontOffice; game: Game) =
  ## Let a person stop playing, and leave their team if they have one.
  let chosen = office.display.chooseManager(game)
  if chosen.isNone: return
  let manager = chosen.get
  let team = if game.managers[manager].club.isSome: game.managers[manager].club
             else: game.managers[manager].nationalTeam
  var question = Message(title: game.managers[manager].fullName)
  if team.isSome:
    question.team = team.get
    question.text = "Resign as manager of $1 and retire from life in CM2 ?" %
      game.clubs[team.get].englishLongName
  else:
    question.heading = gameName
    question.text = "Retire as a manager in CM9798 ?"
  if not office.display.confirm(question): return
  if team.isSome: office.resign(game, team.get, isRetiring = true)
  var after = office.readGame
  let free = after.managers[manager].human.get
  after.retire(manager)
  office.storeRetirement(after, free)

proc handle(office: FrontOffice; item: ManagersItem) =
  ## Do what a button of the menu is for.
  let game = office.readGame
  case item
  of reputationsItem: office.showManagerTable(byReputation)
  of pointsItem: office.showManagerTable(byPoints)
  of jobNewsItem: office.showManagerTable(byDanger)
  of addItem: office.addManagers
  of resignItem, holidayItem:
    if not game.hasLeader(orOnHoliday = true): office.display.tell(needsManager)
    else:
      let team = office.chooseOwnTeam
      if team.isNone: discard
      elif item == resignItem: office.resign(game, team.get)
      else: office.offerHoliday(game, team.get)
  of retireItem:
    if game.humans.len == 0: office.display.tell(needsManager)
    else: office.offerRetirement(game)
  of hallOfFameItem: office.showHallOfFame

proc showManagers*(office: FrontOffice) =
  ## Show the menu until the player leaves it.
  while true:
    office.display.show(menuPage(office.display.lettering, office.readGame, managersMenu()))
    let number = office.display.ask
    if number == doneTarget: return
    office.handle(ManagersItem.clicked(number))
