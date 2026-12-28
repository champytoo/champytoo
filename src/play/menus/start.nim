## From the start of the program to a game that can be played.

import std/[options, strutils]
import ../../io/texts
import ../../ui/[display, notices]
import ../../world/game_store
import ../managers/manager_tables
import ../[doors, typing]
import database_editor, game_import, game_options, game_shelf, menus, new_game, slots

proc chooseStart(display: Display; shelf: GameShelf): Option[StartItem] =
  ## What to begin with; none to leave the program.
  display.show(startPage(display.lettering, shelf.folder, shelf.additions))
  let number = display.ask
  for item, target in startTargets:
    if number == target: return some(item)
  none(StartItem)

proc restoreGame(display: Display; shelf: GameShelf): bool =
  ## Go on with a saved game, if the player chooses one.
  let game = display.chooseGame(shelf.readSlots, $restoreItem, shelf.describeAutosave)
  result = false
  if game.isNone: shelf.store.slot = none(SlotNumber)
  else: result = display.openGame(shelf, game.get, $restoreItem)

proc deleteGame(display: Display; shelf: GameShelf) =
  ## Delete a saved game, if the player is sure.
  let slots = shelf.readSlots
  let slot = display.chooseSlot(slots, $deleteItem, onlyUsed = true)
  shelf.store.slot = slot
  if slot.isSome and display.confirm(warnOfLoss($deleteItem, slots[slot.get])):
    shelf.store.delete(slot.get)

proc typeFolder(display: Display; before: string): string =
  ## Let the player type the path of a folder; "" if they give up.
  let folder = display.askForText(TextRequest(title: $changeFolderItem,
    prompt: "Please enter full path name of directory", mostLetters: mostFolderLetters,
    text: if before.readable == before: before else: ""))
  folder.get("").strip(leading = false, chars = {'\\'})

proc askForFolder(display: Display; shelf: GameShelf) =
  ## Let the player say where the files of the game are.
  let before = shelf.folder
  let answer = display.askForFolder(before)
  let folder = case answer.kind
    of chosenFolder: answer.folder
    of noFolder: ""
    of noDialog: display.typeFolder(before)
  if folder == "": return
  let missing = shelf.missingFiles(folder)
  if missing.len == 0: shelf.changeFolder(folder)
  else: display.tell(Message(heading: gameName, title: $changeFolderItem,
                             text: missing.describeMissing(folder)))

proc editDatabase(display: Display; shelf: GameShelf) =
  ## The same, if there is a database.
  let missing = shelf.missingFiles(shelf.folder)
  if missing.len == 0: database_editor.editDatabase(display, shelf)
  else: display.tell(Message(heading: gameName, title: $editItem,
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
    of changeFolderItem: display.visit(display.askForFolder(shelf))
    of bestManagersItem: display.visit(menus.showHallOfFame)
    of choicesItem:
      display.visit: shelf.store.keepChoices(display.decide(shelf.store.choices))
      menus.store.keepPreferences(menus.display.preferences, menus.display.matchSpeed)
    of editItem: display.visit(display.editDatabase(shelf))
    of importItem:
      display.visit: result = display.importGame(shelf)
      isReady = result
  shelf.endStart
