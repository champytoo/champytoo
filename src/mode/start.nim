## From the start of the program to a game that can be played.

import std/[options, strutils, times]
import ../io/texts
import ../ui/[bars, display, notices, page]
import front_office, game_import, game_options, game_shelf, manager_tables, new_game, slots, typing

const
  logos = [Photo(file: "silogo.pcx"), Photo(file: "eidos.pcx")]
  logoTime = initDuration(seconds = 15)
  patience = initDuration(seconds = 5) ## when nobody plays

proc chooseStart(display: Display; shelf: GameShelf; isAutomatic: bool): Option[StartItem] =
  ## What to begin with; none to leave the program. When nobody plays the page opens anew now and
  ## then.
  while true:
    display.show(startPage(display.lettering, shelf.readFolder, shelf.additions))
    let number = display.askFor(if isAutomatic: some(patience) else: none(Duration))
    if number == some(doneTarget): break
    for item, target in startTargets:
      if number == some(target): return some(item)
  none(StartItem)

proc restoreGame(display: Display; shelf: GameShelf; isAutomatic: bool): bool =
  ## Go on with a saved game, if the player chooses one.
  let slots = shelf.readSlots
  let game = if isAutomatic: some(SavedGame(slot: some(SlotNumber.low)))
             else: display.chooseGame(slots, $restoreItem, shelf.describeAutosave)
  result = false
  if game.isNone: shelf.choose(none(SlotNumber))
  else: result = display.openGame(shelf, game.get, $restoreItem)

proc deleteGame(display: Display; shelf: GameShelf; isAutomatic: bool) =
  ## Delete a saved game, if the player is sure.
  let slots = shelf.readSlots
  let slot = if isAutomatic: some(SlotNumber.low)
             else: display.chooseSlot(slots, $deleteItem, onlyUsed = true)
  shelf.choose(slot)
  if slot.isSome and display.confirm(warnOfLoss($deleteItem, slots[slot.get])):
    shelf.delete(slot.get)

proc typeFolder(display: Display; before: string): string =
  ## Let the player type the path of a folder; "" if they give up.
  let folder = display.askForText(TextRequest(title: $changeFolderItem,
    prompt: "Please enter full path name of directory", mostLetters: mostFolderLetters,
    text: if before.readable == before: before else: ""))
  folder.get("").strip(leading = false, chars = {'\\'})

proc askForFolder(display: Display; shelf: GameShelf) =
  ## Let the player say where the files of the game are.
  let answer = display.askForFolder(shelf.readFolder)
  let folder = case answer.kind
    of chosenFolder: answer.folder
    of noFolder: ""
    of noDialog: display.typeFolder(shelf.readFolder)
  if folder == "": return
  let missing = shelf.missingFiles(folder)
  if missing.len == 0: shelf.changeFolder(folder)
  else: display.tell(Message(heading: gameName, title: $changeFolderItem,
                             text: missing.describeMissing(folder)))

proc showStart*(office: FrontOffice; shelf: GameShelf; rules: NewGameRules): bool =
  ## Show the logos and the first menu, until there is a game to play. True if it is one that was
  ## saved.
  let display = office.display
  shelf.beginStart
  for logo in logos: display.showPhoto(logo, logoTime)
  shelf.readShared
  var isReady = false
  result = false
  while not isReady:
    let item = display.chooseStart(shelf, rules.isAutomatic)
    if item.isNone:
      office.quit
      return
    case item.get
    of newGameItem: isReady = office.beginNewGame(shelf, rules)
    of restoreItem:
      display.visit: result = display.restoreGame(shelf, rules.isAutomatic)
      isReady = result
    of deleteItem: display.visit(display.deleteGame(shelf, rules.isAutomatic))
    of changeFolderItem: display.visit(display.askForFolder(shelf))
    of bestManagersItem: display.visit(office.showHallOfFame)
    of choicesItem:
      display.visit: shelf.keepChoices(display.decide(shelf.readChoices))
      office.keepPreferences
    of importItem:
      display.visit: result = display.importGame(shelf)
      isReady = result
  shelf.endStart
