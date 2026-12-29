## Let the player go through folders, for the files of the game and for saves of the original.

import std/[options, os]
import ../../io/[game_files, texts]
import ../../original_saves/[original_folder, stored_games]
import ../../ui/[display, languages, list_pages, menus, page_parts, wording]
import ../../world/game_store
import game_shelf, menus

# --- From folder to folder ---
# We only look into a folder when the player opens it.

type
  Finds* = object
    ## What a folder has of what the player looks for.
    rows*: seq[FolderRow]
    subtitle*, advice*: string
  FolderSearch* = object
    title*: string
    question*: string ## on the page with the places to begin at
    places*: seq[Place]
    prompt*, typed*: string ## to type a folder, and what is there already
    look*: proc (folder: string): Finds {.gcsafe.}
    take*: proc (folder: string; row: int): bool {.gcsafe.}
      ## Do something with what the player has chosen. False to go on looking.

proc typeFolder(display: Display; search: FolderSearch): Option[string] =
  ## Let the player type a folder; none if they give up, or if there is no such folder.
  let typed = display.askForText(TextRequest(title: search.title, prompt: search.prompt,
    text: search.typed, mostLetters: mostFolderLetters)).get("")
  if typed == "": return none(string)
  result = findFolder(typed)
  if result.isNone:
    display.tell(Message(heading: search.title, title: tr"No Such Folder",
                         text: tr("There is no folder <{folder}>.", folder = typed)))

proc choosePlace(display: Display; search: FolderSearch): Option[string] =
  ## Where to begin; none if the player does not want to any more.
  result = none(string)
  var names: seq[string]
  for place in search.places: names.add place.name
  names.add tr"Type A Folder"
  while result.isNone:
    display.show(placesPage(display.lettering, search.title, search.question, names))
    let number = display.ask
    if number == doneTarget: return
    result = if number < search.places.len: findFolder(search.places[number].folder)
             else: display.typeFolder(search)

proc choose(display: Display; view: var FolderView): Option[int] =
  ## A row of a folder; none to leave it.
  result = none(int)
  while result.isNone:
    display.show(folderPage(display.lettering, view))
    let number = display.ask
    if number == doneTarget: return
    if not view.pages.turn(number):
      result = some(view.pages.rowsShown(view.rows.len).a + number - firstFolderTarget)

proc goThrough(display: Display; search: FolderSearch; start: string): bool =
  ## Go from this folder to others. False if the player leaves.
  var folder = start
  result = false
  while not result:
    let finds = search.look(folder)
    var view = FolderView(title: search.title, subtitle: finds.subtitle, advice: finds.advice,
                          path: folder.readable, rows: finds.rows)
    var folders: seq[string] ## of the rows after the finds, which come first
    let above = folder.parentDir
    if above notin ["", folder]:
      folders.add above
      view.rows.add FolderRow(name: "..", note: tr"Folder Above")
    for inner in folder.listFolders:
      folders.add inner
      view.rows.add FolderRow(name: inner.extractFilename.readable, note: tr"Folder")
    view.pages = Pages(shown: 1, count: view.rows.len.countPages)
    let row = display.choose(view)
    if row.isNone: return
    if row.get < finds.rows.len: result = search.take(folder, row.get)
    else: folder = folders[row.get - finds.rows.len]

proc search*(display: Display; search: FolderSearch): bool =
  ## Let the player search. False if they leave without a find.
  result = false
  while not result:
    let start = display.choosePlace(search)
    if start.isNone: return
    result = display.goThrough(search, start.get)

# --- Game import ---
# Let the player find a game that the original has saved, keep it among the port's own, and go on
# with it.

func title(): string = importItem.trName

proc keep(display: Display; shelf: GameShelf; folder: string; game: OriginalGame): bool =
  ## Put a game in a slot that the player chooses, and open it. False if nothing comes of it.
  let slots = shelf.readSlots
  let slot = display.chooseSlot(slots, tr"Where to Keep It ?", onlyUsed = false)
  if slot.isNone: return false
  let old = slots[slot.get]
  if old.isUsed and not display.confirm(warnOfLoss(title(), old)): return false
  display.showBusy(Message(heading: title(), isLine: true,
                           text: tr("Importing <{name}> data", name = game.name)), noticeableTime)
  try: shelf.importGame(folder, game, slot.get)
  except SavedGameError as error:
    display.tell(Message(heading: title(), title: game.name, text: error.msg))
    return false
  if game.version == some(version281):
    display.tell(Message(heading: title(), title: game.name,
      text: tr("It was saved by version 2.81, which did not know the most that each club pays a " &
               "player. That begins anew. All else is as you left it.")))
  display.openGame(shelf, SavedGame(slot: slot), title())

proc describe(games: seq[OriginalGame]): Finds =
  ## What the page of a folder with these games says.
  result = Finds(subtitle: tr"Choose a Folder",
    advice: tr"Look for the folder of Championship Manager 97/98 where you saved your game.")
  if games.len > 0:
    result.subtitle = tr"Choose a Saved Game"
    result.advice = tr"Choose the saved game to go on with."
  for game in games:
    let day = if game.date.isSome: game.date.get.shortDate else: ""
    result.rows.add FolderRow(name: game.name, note: day, isFind: true)

proc importGame*(display: Display; shelf: GameShelf): bool =
  ## True if there is a game now to go on with.
  var games: seq[OriginalGame] ## in the folder whose page is shown
  display.search(FolderSearch(title: title(), question: tr"Where Is Your Saved Game ?",
    places: shelf.listPlaces,
    prompt: tr"Please enter the folder with your saved game. ~ is your home folder",
    look: proc (folder: string): Finds =
      games = folder.listOriginalGames
      games.describe,
    take: proc (folder: string; row: int): bool = display.keep(shelf, folder, games[row])))
