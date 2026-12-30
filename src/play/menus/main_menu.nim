## The front menu before each day, and the menus that it leads to.

import std/[options, times]
import ../../sim/[games, lists, teams]
import ../../sim/clubs/finances
import ../../sim/managers/boards
import ../../sim/teams/team_kinds
import ../../ui/[board_news, competition_menus, credits, display, languages, menus,
                 notices, page_parts]
import ../../world/[guests, record_books, worlds]
import ../doors
import ../competitions/competition_pages
import ../days/awards
import ../managers/manager_pages
import ../teams/team_pages
import ../transfers/transfers
import game_options, menus
import ../../ui/transfers as pages

# --- Options menu ---
# Saving, the credits and the game options.

proc saveAndOffer(menus: Menus) =
  ## Save the game, and ask whether that was all for today.
  menus.save(isSilent = false)
  if menus.display.confirm(Message(heading: gameName, title: quitItem.trName, isLine: true,
                                   text: tr"Quit and return to the first menu?")):
    menus.doors.quitGame()

proc quitUnsaved(menus: Menus) =
  ## Leave the game without saving it, if the player is sure.
  if menus.display.confirm(Message(heading: gameName, title: quitItem.trName, isLine: true,
      text: tr"Quit without saving and return to the first menu?")):
    menus.doors.quitGame()

proc showCredits(display: Display; game: Game) =
  ## Let the player read who made the game.
  var shown = 1
  while true:
    display.show(creditsPage(display.lettering, game, gameName, shown))
    let number = display.ask
    if number == doneTarget: return
    if number notin [backTarget, nextTarget]: continue
    # A controller goes back from the first page too, which has only one of these buttons.
    let isForward = display.turning.get(if number == nextTarget: toNextPage else: toPreviousPage) ==
      toNextPage
    shown = display.turnPage(shown, creditsPageCount, if isForward: 1 else: -1)

proc showOptions*(menus: Menus) =
  ## Show the menu until the player leaves it.
  while true:
    let menu = optionsMenu(menus.hasNewItems)
    menus.display.show(menuPage(menus.display.lettering, menus.game, menu))
    let number = menus.display.ask
    if number == doneTarget: return
    case OptionsItem.clicked(number)
    of saveItem: menus.saveAndOffer
    of creditsItem: menus.display.showCredits(menus.game)
    of choicesItem: menus.display.showGameOptions(menus.store, some(menus.game))
    of quitItem: menus.quitUnsaved

# --- Competition menus ---
# Let the player choose a competition, or the awards.

proc open(menus: Menus; menu: CompetitionMenu) {.gcsafe.}

proc open(menus: Menus; item: CompetitionItem) =
  ## Show what a button leads to.
  case item.kind
  of competitionItem: menus.doors.openCompetition(menus.game.famous[item.competition])
  of playersItem: menus.showPlayerTables(menus.game.famous[item.competition])
  of minorItem: menus.open(minorMenu())

proc open(menus: Menus; menu: CompetitionMenu) =
  ## Show the menu of one part of the world until the player leaves it.
  while true:
    menus.display.show(competitionMenuPage(menus.display.lettering, menus.game, menu))
    let number = menus.display.ask
    if number == doneTarget: return
    menus.open(menu.items[number])

proc showCompetitions*(menus: Menus) =
  ## Show the menu of the parts of the world until the player leaves it.
  let (world, display) = (menus.world, menus.display)
  while true:
    display.show(topicMenuPage(display.lettering, world.game))
    let number = display.ask
    if number == doneTarget: return
    let topic = CompetitionTopic.clicked(number)
    case topic
    of monthlyAwards: display.showMonthlyAwards(world.game, world.trophies.months)
    of annualAwards: display.showAnnualAwards(world.game, world.listSeasonAwards)
    of internationalTopic .. portugueseTopic: menus.open(findMenu(topic))

# --- Transfer menu ---
# The menu that leads to the lists of transfers and to the search for players.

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
      display.showMonths(world.game, world.transfers, page,
                         keepsWrongYear = wrongTransferYear in menus.kept)

# --- Main menu ---
# Show the front menu before each day, until the player goes on.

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
  menus.display.tell(game.tellOpinion(team, finances, overflowingTrust in menus.kept))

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
