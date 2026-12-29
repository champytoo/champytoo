## The front menu before each day, and the menus that it leads to.

import std/[options, sequtils, setutils, strutils, times]
import ../../sim/[games, lists, teams]
import ../../sim/clubs/finances
import ../../sim/managers/boards
import ../../sim/teams/team_kinds
import ../../ui/[board_news, competition_menus, credits, display, game_options, languages, menus,
                 notices, page_parts]
import ../../world/[game_store, guests, record_books, worlds]
import ../doors
import ../competitions/competition_pages
import ../days/awards
import ../managers/manager_pages
import ../teams/team_pages
import ../transfers/transfers
import menus
import ../../ui/transfers as pages

# --- Game options ---
# Let the player decide how a new game is to be, or see what was decided about this one. How the
# program is to be can change in both places.

proc chooseCrtLook(display: Display; game: Game) =
  ## Let the player choose how the picture looks. It changes with each click.
  display.visit:
    while true:
      display.show(crtPage(display.lettering, game, display.crt))
      let number = display.ask
      if number == doneTarget: break
      display.crt.choose(number)

proc choosePhotos(display: Display; store: GameStore) =
  ## Let the player choose the photos behind the pages, and see them at once.
  display.visit:
    while true:
      let photos = store.library.listPhotos
      let current = store.findPhotos
      let row = display.pick(photosView(photos.mapIt(it.name),
                                        photos.filterIt(it.folder == current).mapIt(it.name).join,
                                        fades = screenFades in display.preferences))
      if row.isNone: break
      if row.get == photos.len:
        display.preferences[screenFades] = screenFades notin display.preferences
      else:
        store.keepPhotos(photos[row.get].name)
        display.usePhotos(photos[row.get].folder)

proc ask(display: Display; store: GameStore; game: Game; choices: set[GameChoice];
         isFixed: bool): int =
  ## Show the page until the player wants something else than to change a preference.
  let sounds = store.findSounds
  while true:
    let look = if display.canShowCrt: some(display.crt.look) else: none(CrtLook)
    display.show(gameOptionsPage(display.lettering, game, choices, display.preferences, sounds,
                                 display.matchSpeed, look, isFixed))
    result = display.ask
    if result < firstPreferenceTarget or result == doneTarget: return
    if result == speedTarget: display.matchSpeed = display.matchSpeed.next
    elif result == crtTarget: display.chooseCrtLook(game)
    elif result == photosTarget: display.choosePhotos(store)
    else:
      display.preferences.change(Preference.clicked(result - firstPreferenceTarget), sounds)

proc decide*(display: Display; store: GameStore): set[GameChoice] =
  ## What the player wants for new games.
  result = store.choices
  while true:
    let number = display.ask(store, Game(), result, isFixed = false)
    if number == doneTarget: return
    let choice = GameChoice.clicked(number)
    result[choice] = choice notin result

proc showChoices(display: Display; store: GameStore; game: Game) =
  ## What was decided about a game cannot be changed any more.
  while display.ask(store, game, game.choices, isFixed = true) != doneTarget: discard

# --- Options menu ---
# Saving, the credits and the fan club.

const fanClubSite = "http://www.techcities.co.uk"

func describeFanClub(): string =
  tr("The Sports Interactive team are delighted to support this long-awaited fan club which has " &
     "been set up by Marc Duffy (Doubli) and J.S Foo (Plastiqe), who have followed the game " &
     "since its very release back in 1992. Everything you need to know about the fan-club can be " &
     "found at the Techcities UK Official Championship Manager Fan Club :") & " > >" & fanClubSite

proc saveAndOffer(menus: Menus) =
  ## Save the game, and ask whether that was all for today.
  menus.save(isSilent = false)
  if menus.display.confirm(Message(heading: gameName, title: quitItem.trName, isLine: true,
                                   text: tr"Quit and return to the first menu ?")):
    menus.doors.quitGame()

proc quitUnsaved(menus: Menus) =
  ## Leave the game without saving it, if the player is sure.
  let place = tr("ChampyToo keeps your place. <{button}> offers it as an autosave until you play " &
                 "another game.", button = restoreItem.trName)
  if menus.display.confirm(Message(heading: gameName, title: quitItem.trName,
      text: place & " >" & tr"Quit and return to the first menu ?")):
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
    of choicesItem:
      menus.display.showChoices(menus.store, menus.game)
      menus.store.keepPreferences(menus.display)
    of fanClubItem:
      menus.display.tell(Message(heading: gameName, photo: creditsPhoto, text: describeFanClub(),
                                 title: tr"Official Championship Manager Fanclub"))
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
