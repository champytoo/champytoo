## The pages about managers, and what the people who play can decide about their own career.

import std/options
import ../../sim/[games, teams]
import ../../sim/managers/[career_notes, manager_tables]
import ../../ui/[display, languages, list_pages, managers, menus, names, notices, page_parts]
import ../../world/[game_store, jobs, worlds]
import ../menus/menus
import jobs, new_managers

# --- Manager career ---
# Show what a manager has done, until the player leaves the page.

proc askForButton(display: Display; career: CareerPage): int =
  ## Wait for a button that leads to something else than what is shown.
  while true:
    result = display.ask(ignored = some(ord(career.topic)))
    let isPastEnd = result == previousNotes and career.shown == 1 or
      result == nextNotes and career.shown == career.pageCount
    if not isPastEnd: return

proc showManagerCareer*(display: Display; game: Game; manager: ManagerId;
                        notes: sink seq[CareerNote]; writesWrongPlaces: bool) =
  ## Show all notes about him at first, and then those that the player chooses. They are a copy
  ## (`sink`), as the pages that this one leads to can add some.
  var career = CareerPage(manager: manager, notes: notes, shown: 1,
                          writesWrongPlaces: writesWrongPlaces)
  while true:
    display.show(managerCareerPage(display.lettering, game, career))
    let number = display.askForButton(career)
    case number
    of doneTarget: return
    of previousNotes: dec career.shown
    of nextNotes: inc career.shown
    else:
      career.topic = CareerTopic.clicked(number)
      career.notes = notes.about(career.topic)
      career.shown = 1

# --- Manager choice ---
# Let one of the people who play say who they are.

proc chooseManager*(display: Display; game: Game): Option[ManagerId] =
  ## The manager as whom they play. A single one is not asked.
  if game.humans.len == 0: return none(ManagerId)
  if game.humans.len == 1: return some(game.humans[HumanId(0)].manager)
  result = none(ManagerId)
  var pages = Pages(shown: 1, count: countPages(game.humans.len, peoplePerPage))
  while true:
    display.show(managerChoicePage(display.lettering, game, pages))
    let number = display.ask
    case number
    of doneTarget: return
    of previousPeople: pages.shown = max(pages.shown - 1, 1)
    of nextPeople: pages.shown = min(pages.shown + 1, pages.count)
    else:
      let person = HumanId((pages.shown - 1) * peoplePerPage + number)
      return some(game.humans[person].manager)

# --- Manager tables ---
# Show who is the best manager, and who may lose their job.

func listRows(game: Game; kind: ManagerTableKind; overflowsTrust: bool): seq[TableRow] =
  case kind
  of byReputation, byPoints: game.rankManagers(kind)
  of byDanger: game.rankJobs(overflowsTrust)

func findHuman(game: Game; rows: seq[TableRow]; kind: ManagerTableKind): int =
  ## The first row that is about one of the people who play, or the first of all.
  for i, row in rows:
    if game.isHuman(row, kind): return i
  0

proc showManagerTable(menus: Menus; kind: ManagerTableKind) =
  ## Show a table, from the page with one of the people who play, until the player leaves it.
  template game: untyped = menus.game
  let rows = game.listRows(kind, menus.overflowsTrust)
  if rows.len == 0:
    menus.display.tell(emptyTable(kind))
    return
  let count = (rows.len + rowsPerPage - 1) div rowsPerPage
  var shown = game.findHuman(rows, kind) div rowsPerPage + 1
  while true:
    menus.display.show(managerTablePage(menus.display.lettering, game, kind, rows, shown, count,
                                        menus.writesWrongPlaces))
    var number = menus.display.ask
    while number == previousTarget and shown == 1 or number == nextTarget and shown == count:
      number = menus.display.ask
    if number == doneTarget: return
    elif number == previousTarget: dec shown
    elif number == nextTarget: inc shown

func listPeople*(game: Game): seq[BestManager] =
  ## What the people who play have earned so far.
  result = @[]
  for manager in game.managers.items:
    if manager.human.isSome:
      let club = if manager.club.isSome: game.clubs[manager.club.get].englishShortName
                 else: tr"No Club"
      result.add BestManager(name: manager.fullName, club: club, points: manager.points)

proc showHallOfFame*(menus: Menus) =
  ## Show the best managers of all games, with those of this one as they stand now.
  template game: untyped = menus.game
  let best = menus.store.bestManagers.rankBest(game.listPeople)
  menus.display.show(hallOfFamePage(menus.display.lettering, game, best))
  discard menus.display.ask

# --- Manager menu ---
# Let the people who play look at their careers, join, resign, go on holiday or retire.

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
