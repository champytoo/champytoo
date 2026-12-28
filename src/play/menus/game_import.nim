## Let the player find a game that the original has saved, keep it among the port's own, and go on
## with it.

import std/[options, os, sequtils]
import ../../io/texts
import ../../original_saves/[original_folder, stored_games]
import ../../ui/[bars, display, import_pages, list_pages, wording]
import ../typing
import game_shelf, slots

type Choice = object
  ## A row of a folder's page, and what it leads to.
  row: FolderRow
  game: Option[OriginalGame]
  folder: string ## if it is no game

const
  title = $importItem
  otherPlace = "Type A Folder"
  oldGame = "It was saved by version 2.81, which did not know the most that each club pays a " &
    "player. That begins anew. All else is as you left it."

proc typeFolder(display: Display; shelf: GameShelf): Option[FolderContents] =
  ## Let the player type where the games are; none if they give up, or there is no such folder.
  let folder = display.askForText(TextRequest(title: title,
    prompt: "Please enter the folder with your game. ~ is your home folder",
    mostLetters: mostFolderLetters)).get("")
  if folder == "": return
  result = shelf.look(folder)
  if result.isNone:
    display.tell(Message(heading: title, title: "No Such Folder",
                         text: "There is no folder <" & folder & ">."))

proc choosePlace(display: Display; shelf: GameShelf): Option[FolderContents] =
  ## Where to begin; none if the player does not want to any more.
  let places = shelf.listPlaces
  result = none(FolderContents)
  while result.isNone:
    display.show(placesPage(display.lettering, places.mapIt(it.name) & otherPlace))
    let number = display.ask
    if number == doneTarget: return
    result = if number < places.len: shelf.look(places[number].folder)
             else: display.typeFolder(shelf)

func listChoices(contents: FolderContents): seq[Choice] =
  ## The games come first, as they are what the player looks for.
  result = @[]
  for game in contents.games:
    let day = if game.date.isSome: game.date.get.shortDate else: ""
    result.add Choice(row: FolderRow(name: game.name, note: day, isGame: true), game: some(game))
  let above = contents.folder.parentDir
  if above notin ["", contents.folder]:
    result.add Choice(row: FolderRow(name: "..", note: "Folder Above"), folder: above)
  for folder in contents.folders:
    result.add Choice(row: FolderRow(name: folder.extractFilename.readable, note: "Folder"),
                      folder: folder)

proc choose(display: Display; contents: FolderContents; choices: seq[Choice]): Option[Choice] =
  ## Something in a folder; none to leave it.
  let path = contents.folder.readable
  var pages = Pages(shown: 1, count: choices.len.countPages)
  while true:
    display.show(folderPage(display.lettering, path, choices.mapIt(it.row), pages))
    let number = display.ask
    case number
    of doneTarget: break
    of previousTarget: pages.shown = max(pages.shown - 1, 1)
    of nextTarget: pages.shown = min(pages.shown + 1, pages.count)
    else: return some(choices[pages.rowsShown(choices.len).a + number - firstRowTarget])
  none(Choice)

proc keep(display: Display; shelf: GameShelf; folder: string; game: OriginalGame): bool =
  ## Put a game in a slot that the player chooses, and open it. False if nothing comes of it.
  let slots = shelf.readSlots
  let slot = display.chooseSlot(slots, "Where to Keep It ?", onlyUsed = false)
  if slot.isNone: return false
  let old = slots[slot.get]
  if old.isUsed and not display.confirm(warnOfLoss(title, old)): return false
  display.showBusy(Message(heading: title, text: "Importing <" & game.name & "> data",
                           isLine: true), noticeableTime)
  try: shelf.importGame(folder, game, slot.get)
  except SavedGameError as error:
    display.tell(Message(heading: title, title: game.name, text: error.msg))
    return false
  if game.version == some(version281):
    display.tell(Message(heading: title, title: game.name, text: oldGame))
  display.openGame(shelf, SavedGame(slot: slot), title)

proc importFrom(display: Display; shelf: GameShelf; start: FolderContents): bool =
  ## Let the player go from folder to folder until a game is open. False if they leave.
  var contents = start
  result = false
  while not result:
    let choice = display.choose(contents, contents.listChoices)
    if choice.isNone: return
    if choice.get.game.isSome: result = display.keep(shelf, contents.folder, choice.get.game.get)
    else: contents = shelf.look(choice.get.folder).get(contents)

proc importGame*(display: Display; shelf: GameShelf): bool =
  ## True if there is a game now to go on with.
  result = false
  while not result:
    let contents = display.choosePlace(shelf)
    if contents.isNone: return
    result = display.importFrom(shelf, contents.get)
