## From the start of the program to a game that can be played, a new one or a saved one.

import std/[options, setutils, strutils, times]
import ../../io/[game_files, texts]
import ../../sim/games
import ../../ui/[database_pages, display, languages, menus, notices, page_parts]
import ../../world/[creation, game_store]
import ../doors
import ../managers/[manager_pages, new_managers]
import data_import, database_editor, folder_search, game_options, game_shelf, menus

# --- New game ---
# Let the player begin a new game: which leagues, in which slot, under which name.

type NewGameRules* = object
  ## Mistakes of the original:
  warnsOfSpace*: bool ## that the disk is full, when the player only wants to keep an old game
  runsTitleTogether*: bool ## as in `EnglishGame`
  forgetsLeagues*: bool ## Whoever has chosen none has to begin anew at the first menu.

const stepTime = initDuration(milliseconds = 400) ## that the player is at least told of a step

func title(): string = newGameItem.trName

func noSpace(): Message =
  ## A bug of the original: it says so when the player does not want to lose the game that is there.
  Message(heading: title(), title: tr"Not Enough Space",
          text: tr("There is not enough space on the hard disk to create a new game. Each new " &
                   "game requires approximately 22.5 Megabytes of hard disk space."))

func noLeagues(): Message =
  Message(heading: gameName, title: tr"Error",
          text: tr("{game} must have at least one league selected to run.", game = gameName))

proc chooseLeagues*(display: Display; version = ""; rules = NewGameRules();
                    offered = Country.fullSet): Option[set[Country]] =
  ## The leagues that are played match by match, as many as the player likes of those that are
  ## `offered`; none if the player goes back.
  var chosen: set[Country]
  while true:
    display.show(leaguesPage(display.lettering, chosen, version, offered))
    let number = display.ask
    if number == escapeTarget: break
    elif number != doneTarget:
      let league = leaguesInOrder[number]
      chosen[league] = league notin chosen
    elif chosen != {}: return some(chosen)
    else:
      display.tell(noLeagues())
      if rules.forgetsLeagues: break
  none(set[Country])

proc askForSlot(display: Display; shelf: GameShelf; leagues: set[Country];
                rules: NewGameRules): Option[SlotNumber] =
  ## Where to save the new game.
  let title = describeGame(leagues, hasSpace = not rules.runsTitleTogether)
  display.chooseSlot(shelf.readSlots, title, onlyUsed = false)

proc askForName(display: Display; slot: SlotNumber): Option[string] =
  ## What the player calls the new game.
  display.askForText(TextRequest(title: title(), prompt: tr"Please enter a name for this game",
                                 mostLetters: mostNameLetters, needsText: true,
                                 text: tr("Saved Game #{number}", number = slot)))

proc load(display: Display; shelf: GameShelf; name: string) =
  ## Create the game, and tell what is being done meanwhile.
  let news = tr("Creating <{name}> data", name = name)
  display.showBusy(Message(heading: title(), text: news, isLine: true), stepTime)
  shelf.beginNew
  for step in LoadingStep:
    if step notin emptySteps:
      display.showBusy(Message(heading: title(), title: news, text: step.trName, isLine: true),
                       stepTime)
      display.showProgress(ord(step) / LoadingStep.high.ord)
    shelf.load(step)

proc prepare(display: Display; shelf: GameShelf; rules: NewGameRules;
             slot: SlotNumber): Option[string] =
  ## The name of the new game, if the player gives up what it replaces and gives one.
  let before = shelf.readSlots[slot]
  if before.isUsed and not display.confirm(warnOfLoss(title(), before, isLine = true)):
    if rules.warnsOfSpace: display.tell(noSpace())
    return none(string)
  let givenUp = if before.isUsed: some(slot) else: none(SlotNumber)
  if display.mayReplaceAutosave(shelf, title(), givenUp): display.askForName(slot)
  else: none(string)

func askForDatabase(): Message =
  ## Whether to add the clubs and players, which do not come with the program.
  let need = tr("A new game needs a database with clubs and players, such as that of your copy " &
                "of Championship Manager 97/98.")
  let files = tr("These are the files {files}. They are in the folder where the game is " &
                 "installed, which is usually called CM9798.",
                 files = databaseFiles.listFiles)
  Message(heading: title(), title: tr"Files Are Missing", expectsYes: true,
          text: [need, files, tr"Import them now ?"].join(" >"))

proc findDatabase(display: Display; shelf: GameShelf): Option[Collection] =
  ## The database for a new game. If there is none yet, the player can bring one first.
  let library = shelf.store.library
  if library.listDatabases.len == 0:
    if not display.confirm(askForDatabase()): return none(Collection)
    display.visit(display.importData(shelf))
  display.pickDatabase(library, title())

proc beginNewGame(menus: Menus; shelf: GameShelf; rules: NewGameRules): bool =
  ## Create a game as the player wants it. False if they have changed their mind, or if there are
  ## no clubs and players.
  let display = menus.display
  let (database, version) = (display.findDatabase(shelf), menus.version)
  if database.isNone: return false
  let folder = database.get.folder
  shelf.useDatabase(folder)
  let offered = shelf.findLeagues
  while true:
    # If it has none, the player hears why.
    let leagues = if offered == {}: some(Country.fullSet)
                  else: display.chooseLeagues(version, rules, offered)
    if leagues.isNone: return false
    let faults = shelf.findFaults(leagues.get)
    if faults.len > 0:
      display.tell(faults.tellFaults(title(), folder.readable))
      return false
    shelf.keepLeagues(leagues.get)
    let slot = display.askForSlot(shelf, leagues.get, rules)
    shelf.store.slot = slot
    if slot.isNone: return false
    let name = display.prepare(shelf, rules, slot.get)
    if name.isNone: continue # with the leagues
    shelf.store.name(slot.get, name.get)
    display.load(shelf, name.get)
    menus.addManagers
    return true

# --- Start ---
# The first menu, and what the player can do there before a game is open.

proc chooseStart(menus: Menus; shelf: GameShelf): Option[StartItem] =
  ## What to begin with; none to leave the program.
  let (display, library) = (menus.display, shelf.store.library)
  display.show(startPage(display.lettering, shelf.additions, menus.version,
                         lacksDatabase = library.listDatabases.len == 0))
  let number = try: display.ask
               except PlayerQuit: return none(StartItem)
  for item, target in startTargets:
    if number == target: return some(item)
  none(StartItem)

proc restoreGame(display: Display; shelf: GameShelf): bool =
  ## Go on with a saved game, if the player chooses one.
  let heading = restoreItem.trName
  let game = display.chooseGame(shelf.readSlots, heading, shelf.findAutosave,
                                shelf.store.folder.readable)
  result = false
  if game.isSome and (game.get.slot.isNone or display.mayReplaceAutosave(shelf, heading)):
    result = display.openGame(shelf, game.get, heading)
  else: shelf.store.slot = none(SlotNumber)

proc deleteGame(display: Display; shelf: GameShelf) =
  ## Delete a saved game, if the player is sure.
  let slots = shelf.readSlots
  let slot = display.chooseSlot(slots, deleteItem.trName, onlyUsed = true)
  shelf.store.slot = slot
  if slot.isSome and display.confirm(warnOfLoss(deleteItem.trName, slots[slot.get])):
    shelf.store.delete(slot.get)

proc hasDatabase(display: Display; shelf: GameShelf; item: StartItem): bool =
  ## Has the player imported a database, which this item needs? If not, they are told.
  result = shelf.store.library.listDatabases.len > 0
  if not result:
    display.tell(Message(heading: gameName, title: item.trName,
      text: tr("There is no database yet. Choose <{button}> on the page before.",
               button = importDataItem.trName)))

proc editDatabases(display: Display; shelf: GameShelf) =
  ## Let the player change databases, if they have imported any.
  if display.hasDatabase(shelf, editItem): display.editDatabases(shelf.store.library)

proc importOriginal(display: Display; shelf: GameShelf): bool =
  ## Let the player import a saved game of the original. What it lacks comes from a database.
  display.hasDatabase(shelf, importItem) and display.importGame(shelf)

proc showStart*(menus: Menus; shelf: GameShelf; rules: NewGameRules): bool =
  ## Show the first menu until there is a game to play. True if it is one that was saved. The logos
  ## of the original's makers do not come before it, as they have not made this program.
  let display = menus.display
  shelf.beginStart
  shelf.store.open
  var isReady = false
  result = false
  while not isReady:
    let item = menus.chooseStart(shelf)
    if item.isNone:
      menus.doors.quitProgram()
      return
    case item.get
    of newGameItem: isReady = menus.beginNewGame(shelf, rules)
    of restoreItem:
      display.visit: result = display.restoreGame(shelf)
      isReady = result
    of deleteItem: display.visit(display.deleteGame(shelf))
    of importDataItem: display.visit(display.importData(shelf))
    of bestManagersItem: display.visit(menus.showHallOfFame)
    of choicesItem:
      display.showGameOptions(shelf.store, menus.game, isInGame = false,
                              importMore = proc () = display.importData(shelf))
    of editItem: display.visit(display.editDatabases(shelf))
    of importItem:
      display.visit: result = display.importOriginal(shelf)
      isReady = result
  shelf.endStart
