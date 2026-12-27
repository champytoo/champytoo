## From the start of the program to a game that can be played.

import std/[options, strutils, times]
import ../ui/[bars, display, page]
import front_office, game_shelf, manager_tables, new_game, slots, typing

const
  logos = [Photo(file: "silogo.pcx"), Photo(file: "eidos.pcx")]
  logoTime = initDuration(seconds = 15)
  patience = initDuration(seconds = 5) ## when nobody plays
  mostFolderLetters = 40

proc chooseStart(display: Display; folder: string; isAutomatic: bool): Option[StartItem] =
  ## What to begin with; none to leave the program. When nobody plays the page opens anew now and
  ## then.
  while true:
    display.show(startPage(display.lettering, folder))
    let number = display.askFor(if isAutomatic: some(patience) else: none(Duration))
    if number == some(doneTarget): return none(StartItem)
    for item, target in startTargets:
      if number == some(target): return some(item)

proc restoreGame(display: Display; shelf: GameShelf; isAutomatic: bool): bool =
  ## Go on with a saved game, if the player chooses one.
  let slots = shelf.readSlots
  let game = if isAutomatic: some(SavedGame(slot: some(SlotNumber.low)))
             else: display.chooseGame(slots, $restoreItem, shelf.describeAutosave)
  let slot = if game.isSome: game.get.slot else: none(SlotNumber)
  shelf.choose(slot)
  if game.isNone: return false
  let name = if slot.isSome: slots[slot.get].name else: "Autosave"
  display.showBusy(Message(heading: $restoreItem, isLine: true,
                           text: "Restoring <" & name & "> data"))
  shelf.beginLoading(isNew = false)
  try:
    if slot.isSome: shelf.restore(slot.get) else: shelf.restoreAutosave
  except SavedGameError as error:
    display.tell(Message(heading: $restoreItem, title: name, text: error.msg))
    return false
  true

proc deleteGame(display: Display; shelf: GameShelf; isAutomatic: bool) =
  ## Delete a saved game, if the player is sure.
  let slots = shelf.readSlots
  let slot = if isAutomatic: some(SlotNumber.low)
             else: display.chooseSlot(slots, $deleteItem, onlyUsed = true)
  shelf.choose(slot)
  if slot.isSome and display.confirm(warnOfLoss($deleteItem, slots[slot.get])):
    shelf.delete(slot.get)

proc askForFolder(display: Display; shelf: GameShelf) =
  ## Let the player say where the files of the game are.
  let folder = display.askForText(TextRequest(title: $changeFolderItem,
    prompt: "Please enter full path name of directory", mostLetters: mostFolderLetters,
    text: shelf.readFolder))
  if folder.get("") != "": shelf.changeFolder(folder.get.strip(leading = false, chars = {'\\'}))

proc showStart*(office: FrontOffice; shelf: GameShelf; rules: NewGameRules): bool =
  ## Show the logos and the first menu, until there is a game to play. True if it is one that was
  ## saved.
  let display = office.display
  shelf.beginStart
  for logo in logos: display.showPhoto(logo, logoTime)
  shelf.readShared
  var isReady = false
  while not isReady:
    let item = display.chooseStart(shelf.readFolder, rules.isAutomatic)
    if item.isNone:
      office.quit
      return
    case item.get
    of newGameItem: isReady = office.beginNewGame(shelf, rules)
    of restoreItem:
      result = display.restoreGame(shelf, rules.isAutomatic)
      isReady = result
    of deleteItem: display.deleteGame(shelf, rules.isAutomatic)
    of changeFolderItem: display.askForFolder(shelf)
    of bestManagersItem: office.showHallOfFame
  shelf.endStart
