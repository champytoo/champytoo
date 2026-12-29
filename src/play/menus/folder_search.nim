## Let the player go through folders: for the game, for saves of the original, and for sounds.

import std/[options, os]
import ../../io/[game_files, sound_files, texts]
import ../../original_saves/[original_folder, stored_games]
import ../../ui/[display, languages, list_pages, menus, page_parts, wording]
import ../../world/game_store
import game_shelf, menus

# --- Folder search ---
# Let the player go from folder to folder until something is found, such as a saved game. We only
# look into a folder when the player opens it.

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
    case number
    of doneTarget: return
    of previousTarget: view.pages.shown = max(view.pages.shown - 1, 1)
    of nextTarget: view.pages.shown = min(view.pages.shown + 1, view.pages.count)
    else: result = some(view.pages.rowsShown(view.rows.len).a + number - firstFolderTarget)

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

proc lookForGames(games: seq[OriginalGame]): Finds =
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
  display.search(FolderSearch(title: title(), question: tr"Where Is Your Saved Game ?",
    places: shelf.listPlaces,
    prompt: tr"Please enter the folder with your saved game. ~ is your home folder",
    look: proc (folder: string): Finds = folder.listOriginalGames.lookForGames,
    take: proc (folder: string; row: int): bool =
      display.keep(shelf, folder, folder.listOriginalGames[row])))

# --- Sound folder ---
# Let the player say where the recordings of Championship Manager 2 are, which version 97/98 came
# without.

func has(recordings: Recordings; sound: Preference): bool =
  case sound
  of crowdSounds: recordings.hasNoises
  of spokenComments: recordings.hasSpeeches
  else: true

proc describe(recordings: Recordings; sound: Preference): Finds =
  ## What the page of a folder says.
  if recordings.has(sound):
    Finds(subtitle: tr"Choose a Folder", advice: tr"The sounds are here.",
          rows: @[FolderRow(name: tr"Use This Folder", note: tr"Sounds", isFind: true)])
  else:
    Finds(subtitle: tr"Choose a Folder",
          advice: tr"The sounds are not here. They are in the folder with <CM2.EXE>.")

proc findSounds*(display: Display; store: GameStore; sound: Preference): bool =
  ## Is there what the player wants to hear? If not, they can look for it. The folder is remembered.
  let known = store.soundFolder
  if known != "" and openRecordings(known).has(sound): return true
  let home = Place(name: tr"Your Home Folder", folder: getHomeDir())
  let search = FolderSearch(title: tr"Sounds Of Matches",
    question: tr"Where Is Championship Manager 2 ?", places: @[home],
    prompt: tr"Please enter full path name of directory", typed: known,
    look: proc (folder: string): Finds = openRecordings(folder).describe(sound),
    take: proc (folder: string; row: int): bool =
      store.keepSoundFolder(folder)
      true)
  display.search(search)
