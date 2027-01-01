## Let the player go through folders, for what the program can use and for saves of the original.

import std/[options, os, sequtils, times]
import ../../io/[game_files, texts]
import ../../original_saves/[original_folder, stored_games]
import ../../ui/[display, languages, menus, wording]
import ../../world/game_store
import game_shelf, menus

# --- From folder to folder ---
# We only look into a folder or an archive when the player opens it.

type
  Finds* = object
    ## What a folder has of what the player looks for.
    rows*: seq[PickRow]
    subtitle*, advice*: string
    canAct*: bool ## Is there anything for the action of the search?
  FolderSearch* = object
    title*: string
    start*: string ## the folder to begin with
    prompt*: string ## to type another one
    noteHead*: string ## above the second column of the list
    target*: string ## where files are copied to, if the player is to know that
    workFolder*: string ## for what has to be unpacked meanwhile
    action*: string ## what a button does with all that is in the folder, if there is one
    look*: proc (folder: string): Finds {.gcsafe.}
    take*: proc (folder: string; row: int): bool {.gcsafe.}
      ## Do something with the row that the player has chosen, or for `actionRow` with all. False
      ## to go on looking.
  Way = tuple[folder: string; row: PickRow] ## from one folder to another

proc typeFolder(display: Display; search: FolderSearch): Option[string] =
  ## Let the player type a folder; none if they give up, or if there is no such folder.
  let typed = display.askForText(TextRequest(title: search.title, prompt: search.prompt,
    mostLetters: mostFolderLetters, needsText: true, isPath: true)).get("")
  if typed == "": return none(string)
  result = findFolder(typed)
  if result.isNone:
    display.tell(Message(heading: search.title, title: tr"No Such Folder",
                         text: tr("There is no folder <{folder}>.", folder = typed)))

proc listWays(folder: string): seq[Way] =
  ## Up, or to the other drives if there is nothing above, and then into the folders.
  result = @[]
  let above = folder.parentDir
  if above notin ["", folder]: result.add (above, PickRow(name: "..", note: tr"Parent folder"))
  else:
    for drive in listDrives():
      if drive != folder:
        result.add (drive, PickRow(name: tr("Drive {letter}", letter = drive[0])))
  for inner in folder.listFolders & folder.listArchives:
    let kind = inner.findKind
    let note = if kind.isNone: tr"Folder"
               else:
                 case kind.get
                 of zipArchive: tr"ZIP file"
                 of isoArchive: tr"ISO file"
                 of imgArchive: tr"IMG file"
    result.add (inner, PickRow(name: inner.extractFilename.readable, note: note))

proc askForAccess(display: Display; title: string) =
  ## Say that the program cannot see any files, and show where the player can change that.
  if display.confirm(Message(heading: title, title: tr"Your Files Are Hidden",
      text: tr("ChampyToo can only see your files if you allow it in the settings of your " &
               "device. Then come back and choose <{button}> again. Open the settings now ?",
               button = title))):
    display.openFileSettings

proc lookInto(search: FolderSearch; folder: string): Finds =
  ## What there is in a folder. One that is hidden from the program would look like an empty one, so
  ## say that. A Mac asks the player only once, and then they have to know where it can be changed.
  result = search.look(folder)
  if folder.mayLookInto: return
  let kind = folder.findKind
  if kind.isSome:
    result.advice =
      if not fileExists(folder):
        tr"This CD cannot be opened inside a ZIP file. Unpack the ZIP file and try again."
      else:
        case kind.get
        of zipArchive: tr"This ZIP file cannot be opened. It may be damaged or need a password."
        of isoArchive: tr"This ISO file cannot be opened. It may be damaged."
        of imgArchive: tr"This IMG file cannot be opened. It may be damaged."
    return
  result.advice = tr"ChampyToo is not allowed to open this folder."
  if defined(macosx):
    result.rows.add PickRow(isFixed: true,
      name: tr"Allow it in System Settings, Privacy & Security, Files and Folders.")

proc watchUnpacking(display: Display; title: string): TellProgress =
  ## Show how much of a CD is unpacked, if that is not done at once. Each one begins anew.
  const patience = initDuration(milliseconds = 200)
  var tell: TellProgress = nil
  result = proc (part: float) =
    if tell == nil:
      tell = display.watchProgress(Message(heading: title, isLine: true,
                                           text: tr"Opening the ZIP file"), patience = patience)
    tell(part)
    if part == 1: tell = nil

proc search*(display: Display; search: FolderSearch): bool =
  ## Let the player go from folder to folder. False if they leave without a find.
  if not display.mayReadFiles:
    display.askForAccess(search.title)
    return false
  var folder = search.start.normalizedPath
  unpackCdsIn(search.workFolder, display.watchUnpacking(search.title))
  defer: forgetArchive()
  result = false
  while not result:
    let (finds, ways) = (search.lookInto(folder), folder.listWays)
    let row = display.pick(PickView(title: search.title, subtitle: finds.subtitle,
      advice: finds.advice, path: folder.readable,
      heads: [tr("Name", context = "the head of a column"), search.noteHead],
      target: search.target.readable, corner: tr"Type a folder",
      action: search.action, canAct: finds.canAct,
      rows: finds.rows & ways.mapIt(it.row), canCancel: true))
    if row.isNone: return
    if row.get == cornerRow: folder = display.typeFolder(search).get(folder)
    elif row.get == actionRow or row.get < finds.rows.len: result = search.take(folder, row.get)
    else: folder = ways[row.get - finds.rows.len].folder

# --- Game import ---
# Let the player find a game that the original has saved, keep it among ChampyToo's own, and go on
# with it.

func title(): string = importItem.trName

func describeLoss(version: GameVersion): string =
  ## What the player should know about a game that another version has saved.
  case version
  of version281, version293: "" # Version 2.81 only lacks what boards pay at most.
  of version9697: tr("It was saved by CM2 96/97, which knew less about clubs and managers. What " &
                     "is missing was made up. The cups of this season go on as they began, and " &
                     "have the rounds of 97/98 from the next season on.")
  of version9596: tr("It was saved by CM2 95/96, which knew less about clubs and managers. What " &
                     "is missing was made up. The cups of this season go on as they began, and " &
                     "have the rounds of 97/98 from the next season on. Only the Anglo-Italian " &
                     "Cup ends now, as 97/98 does not have it.")

proc keep(display: Display; shelf: GameShelf; folder: string; game: OriginalGame): bool =
  ## Put a game in a slot that the player chooses, and open it. False if nothing comes of it.
  let slots = shelf.readSlots
  let slot = display.chooseSlot(slots, tr"Where to Keep It ?", onlyUsed = false)
  if slot.isNone: return false
  let old = slots[slot.get]
  if old.isUsed and not display.confirm(warnOfLoss(title(), old)): return false
  if not display.mayReplaceAutosave(shelf, title(), if old.isUsed: slot else: none(SlotNumber)):
    return false
  display.showBusy(Message(heading: title(), isLine: true,
                           text: tr("Importing <{name}> data", name = game.name)), noticeableTime)
  try: shelf.importGame(folder, game, slot.get)
  except SavedGameError as error:
    display.tell(Message(heading: title(), title: game.name, text: error.msg))
    return false
  let loss = game.version.get.describeLoss
  if loss != "": display.tell(Message(heading: title(), title: game.name, text: loss))
  display.openGame(shelf, SavedGame(slot: slot), title())

proc describe(games: seq[OriginalGame]): Finds =
  ## What the page of a folder with these games says.
  result = Finds(subtitle: tr"Choose a Folder",
    advice: tr"Look for a folder or ZIP file with saved games of CM2 97/98, 96/97 or 95/96.")
  if games.len > 0:
    result.subtitle = tr"Choose a Saved Game"
    result.advice = tr"Choose the saved game to go on with."
  for game in games:
    let day = if game.date.isSome: game.date.get.shortDate else: ""
    result.rows.add PickRow(name: game.name, note: day, isMarked: true)

proc importGame*(display: Display; shelf: GameShelf): bool =
  ## True if there is a game now to go on with.
  var games: seq[OriginalGame] ## in the folder whose page is shown
  display.search(FolderSearch(title: title(), start: getHomeDir(),
    workFolder: shelf.store.library.ownFolder,
    noteHead: tr("Details", context = "the head of a column"),
    prompt: tr"Please enter the folder with your saved game. ~ is your home folder",
    look: proc (folder: string): Finds =
      games = folder.listOriginalGames
      games.describe,
    take: proc (folder: string; row: int): bool = display.keep(shelf, folder, games[row])))
