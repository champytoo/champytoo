## Let the player go from folder to folder until something is found, such as a saved game. We only
## look into a folder when the player opens it.

import std/[options, os]
import ../../io/[folder_listing, texts]
import ../../ui/[bars, display, folder_pages, languages, list_pages]
import ../typing
import game_shelf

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
    else: result = some(view.pages.rowsShown(view.rows.len).a + number - firstRowTarget)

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
