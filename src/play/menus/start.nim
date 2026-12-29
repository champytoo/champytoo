## From the start of the program to a game that can be played.

import std/[options, os]
import ../../io/texts
import ../../ui/[display, folder_pages, languages, notices]
import ../../world/game_store
import ../managers/manager_tables
import ../doors
import database_editor, folder_search, game_import, game_options, game_shelf, menus, new_game, slots

proc chooseStart(display: Display; shelf: GameShelf): Option[StartItem] =
  ## What to begin with; none to leave the program.
  display.show(startPage(display.lettering, shelf.folder, shelf.additions))
  let number = display.ask
  for item, target in startTargets:
    if number == target: return some(item)
  none(StartItem)

proc restoreGame(display: Display; shelf: GameShelf): bool =
  ## Go on with a saved game, if the player chooses one.
  let game = display.chooseGame(shelf.readSlots, restoreItem.trName, shelf.describeAutosave)
  result = false
  if game.isNone: shelf.store.slot = none(SlotNumber)
  else: result = display.openGame(shelf, game.get, restoreItem.trName)

proc deleteGame(display: Display; shelf: GameShelf) =
  ## Delete a saved game, if the player is sure.
  let slots = shelf.readSlots
  let slot = display.chooseSlot(slots, deleteItem.trName, onlyUsed = true)
  shelf.store.slot = slot
  if slot.isSome and display.confirm(warnOfLoss(deleteItem.trName, slots[slot.get])):
    shelf.store.delete(slot.get)

func lookForDatabase(missing: seq[string]): Finds =
  ## What the page of a folder says that lacks these files for a new game.
  if missing.len > 0:
    Finds(subtitle: tr"Choose a Folder",
          advice: missing.describeMissing & " " & tr"Look in other folders.")
  else:
    Finds(subtitle: tr"Choose a Folder",
          advice: tr"New games can use the database here, and the photos if there are any.",
          rows: @[FolderRow(name: tr"Use This Folder", note: tr"Database", isFind: true)])

proc changeFolder(display: Display; shelf: GameShelf) =
  ## Let the player say where the files of the game are.
  discard display.search(FolderSearch(title: changeFolderItem.trName,
    question: tr"Where Are the Database and Photos ?", places: shelf.listDatabasePlaces,
    prompt: tr"Please enter full path name of directory",
    typed: if dirExists(shelf.folder) and shelf.folder.readable == shelf.folder: shelf.folder
           else: "",
    look: proc (folder: string): Finds = shelf.missingFiles(folder).lookForDatabase,
    take: proc (folder: string; row: int): bool =
      shelf.changeFolder(folder)
      true))

proc editDatabase(display: Display; shelf: GameShelf) =
  ## Let the player change the database, if there is one.
  let missing = shelf.missingFiles(shelf.folder)
  if missing.len == 0: database_editor.editDatabase(display, shelf)
  else: display.tell(Message(heading: gameName, title: editItem.trName,
                             text: missing.describeMissing(shelf.folder)))

proc showStart*(menus: Menus; shelf: GameShelf; rules: NewGameRules): bool =
  ## Show the first menu until there is a game to play. True if it is one that was saved. The logos
  ## of the original's makers do not come before it, as they have not made this program.
  let display = menus.display
  shelf.beginStart
  shelf.readShared
  var isReady = false
  result = false
  while not isReady:
    let item = display.chooseStart(shelf)
    if item.isNone:
      menus.doors.leave()
      return
    case item.get
    of newGameItem: isReady = menus.beginNewGame(shelf, rules)
    of restoreItem:
      display.visit: result = display.restoreGame(shelf)
      isReady = result
    of deleteItem: display.visit(display.deleteGame(shelf))
    of changeFolderItem: display.visit(display.changeFolder(shelf))
    of bestManagersItem: display.visit(menus.showHallOfFame)
    of choicesItem:
      display.visit: shelf.store.keepChoices(display.decide(shelf.store))
      menus.store.keepPreferences(menus.display.preferences, menus.display.matchSpeed)
    of editItem: display.visit(display.editDatabase(shelf))
    of importItem:
      display.visit: result = display.importGame(shelf)
      isReady = result
  shelf.endStart
