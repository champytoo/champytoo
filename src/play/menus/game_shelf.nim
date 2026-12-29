## The saved games: beginning one, going on with one, and the copy kept in case of an accident.

import std/[monotimes, options, os, sequtils, sugar, times]
import ../../io/[bytes, game_files, sealed_files, stored_values]
import ../../original_saves/original_folder
import ../../sim/[calendar, football_year]
import ../../sim/start/team_intake
import ../../ui/[display, languages, menus, page_parts, wording]
import ../../world/[creation, game_store, landmarks, new_people, worlds]
import ../matches/match_host

export SavedGameError, team_intake, menus

# --- Autosave ---
# The game in progress, kept beside the player's own saves in case it ends without being saved.
#
# In a quiet moment, between two steps of a day or before the main menu opens, a copy of the world
# is taken. A file is written now and then, and when the program ends. Among the saved games it is
# one more to choose from.
#
# It belongs to the slot of the game. If that holds another save by now the autosave is not
# offered, as saving it would replace that.

type
  Kept = object
    ## Where the game is, as far as its world does not say so.
    slot: int ## a `SlotNumber`
    name: string ## of the slot
    today*: Date
    step: DayStep ## that comes next
    saved: Option[int] ## the mark of the player's own save
  Autosave* = ref object
    path: string
    pause, interval: Duration
    copiedAt, writtenAt: MonoTime
    kept: Kept
    world*: World ## as it was then; none before there is a game

const
  signature = "ChampyToo game in progress\n"
  version = 1

proc newAutosave*(path: string; pause = initDuration(seconds = 2);
                  interval = initDuration(minutes = 5)): Autosave =
  ## Between two copies in the course of a day there is a pause, as each takes a moment, and between
  ## two files an interval.
  Autosave(path: path, pause: pause, interval: interval, writtenAt: getMonoTime())

proc write*(autosave: Autosave; store: GameStore) =
  ## Write the file, if there is a game.
  if autosave.world == nil: return
  autosave.writtenAt = getMonoTime() # also if it fails: the next try is after the interval
  autosave.kept.saved = store.markOfSaved(store.slot.get)
  let head = toStored(autosave.kept)
  var contents: string
  contents.putCount head.len
  contents.add head
  contents.add autosave.world.toSavedGame(autosave.kept.name)
  replaceFile(autosave.path, seal(contents, signature, version))
  store.hasSaved = false

proc isCopyDue*(autosave: Autosave): bool =
  autosave.world == nil or getMonoTime() - autosave.copiedAt >= autosave.pause

proc copy*(autosave: Autosave; world: World; store: GameStore; step: DayStep) =
  ## Remember a quiet moment, and write the file if it is time to or if the player has just saved.
  if autosave.world == nil: autosave.world = World()
  autosave.world[] = world[]
  let slot = store.slot.get
  autosave.kept = Kept(slot: slot, name: store.nameOf(slot), today: world.game.today.get,
                       step: step)
  autosave.copiedAt = getMonoTime()
  if not (store.hasSaved or autosave.copiedAt - autosave.writtenAt >= autosave.interval): return
  try: autosave.write(store)
  except IOError, OSError: discard

proc open(autosave: Autosave): tuple[kept: Kept; rest: Cursor] =
  result.rest = Cursor(data: readFile(autosave.path).openSeal(signature, version))
  readStored(result.rest.takeBytes(result.rest.takeCount), result.kept)

proc forget*(autosave: Autosave) = autosave.world = nil
  ## The game is over. The file stays, and there is nothing to write until the next game.

proc find*(autosave: Autosave; store: GameStore): Option[Kept] =
  ## What the file has, if there is one that can be read and fits the player's own save.
  if not fileExists(autosave.path): return
  let kept = try: autosave.open.kept
             except SealError, StoredError, IOError, OSError: return
  if store.markOfSaved(SlotNumber(kept.slot)) == kept.saved: some(kept) else: none(Kept)

proc restore*(autosave: Autosave; world: World; store: GameStore): DayStep =
  ## Go on from the file, and return the step that comes next. Raises a `SavedGameError` if it is
  ## damaged or cannot be read.
  var (kept, rest) =
    try: autosave.open
    except SealError, StoredError, IOError, OSError:
      raise newException(SavedGameError, tr"The autosave is damaged.")
  world[] = readSavedGame(rest.takeBytes(rest.left))[]
  store.slot = some(SlotNumber(kept.slot))
  store.name(store.slot.get, kept.name)
  kept.step

# --- Game shelf ---
# The saved games, and what it takes to begin a new one or to go on with one of them.

type
  Place* = object
    ## A folder where the player can begin to look for something.
    name*: string ## in a few words
    folder*: string
  GameShelf* = ref object
    world: World ## the game that is played; all parts have the same one
    store*: GameStore
    autosave: Autosave
    nextStep*: Option[DayStep] ## of a game that goes on from the autosave
    wanted: NewWorld
    folder*: string ## of the files that the game comes with
    places*: seq[Place]
    kept: set[Bug]
    additions*: set[StartItem] ## what the first menu offers beyond what the original did
    useFiles: proc (folder: string) {.gcsafe.}

func placeOfOwnCopy*(folder: string): Place =
  ## Where the files are that the game uses.
  Place(name: tr"Your Copy Of The Game", folder: folder)

proc newShelf*(world: World; store: GameStore; folder: string; autosave: Autosave;
               places: seq[Place] = @[]; kept: set[Bug] = {};
               useFiles: proc (folder: string) {.gcsafe.} = nil): GameShelf =
  ## The world is filled when a game is chosen. A new one goes on with its random numbers. `places`
  ## may have games of the original, whose bugs in creating and restoring a game can be `kept`.
  ## `useFiles` lets everybody else know where the files of the game are to be taken from now on.
  GameShelf(world: world, store: store, folder: folder, autosave: autosave, places: places,
            wanted: NewWorld(kept: kept), kept: kept, additions: newItems,
            useFiles: useFiles)

proc beginStart*(shelf: GameShelf) = shelf.world.game.isBeingSetUp = true
  ## The program begins, and there is no game yet.

proc readShared*(shelf: GameShelf) = shelf.store.open(openOfficial(shelf.folder))
  ## Read what belongs to no single game, such as the names of the saved ones.

proc endStart*(shelf: GameShelf) = shelf.world.endSetUp
  ## A game is there now, and can be played.

proc missingFiles*(shelf: GameShelf; folder: string): seq[string] =
  ## Which files a folder lacks for a new game to be made from it.
  openGameFiles(folder.expandTilde).missingFiles

proc findFaults*(shelf: GameShelf; leagues: set[Country]): seq[DatabaseFault] =
  ## Why no game with these leagues can be made from the files in the folder.
  openOfficial(shelf.folder).findFaults(leagues)

proc lookAgain(shelf: GameShelf) =
  ## Use what is in the folder now.
  if shelf.useFiles != nil: shelf.useFiles(shelf.folder)

proc changeFolder*(shelf: GameShelf; folder: string) =
  ## Take the files of the game from this folder from now on.
  let folder = folder.expandTilde.absolutePath.normalizedPath
  for place in shelf.places.mitems:
    if place.folder == shelf.folder: place.folder = folder
  shelf.folder = folder
  shelf.readShared
  shelf.lookAgain

proc readSlots*(shelf: GameShelf): Slots =
  result = default(Slots)
  for number, slot in result.mpairs:
    slot = Slot(name: shelf.store.nameOf(number), isUsed: shelf.store.isUsed(number))

proc describeAutosave*(shelf: GameShelf): Option[string] =
  ## What the player can go on with beside the saved games, if there is anything.
  let kept = shelf.autosave.find(shelf.store)
  if kept.isSome: some(tr("Autosave {day}", day = kept.get.today.shortDate)) else: none(string)

proc findTeams(shelf: GameShelf) =
  ## Look again for the clubs that the rules know: another program may have mixed them up.
  shelf.world.game.findTeams(shelf.world.names, mixesUpClubs = mixedUpClubs in shelf.kept)

proc restoreAutosave(shelf: GameShelf) =
  ## Go on with it. Raises a `SavedGameError` if that is not possible.
  shelf.nextStep = some(shelf.autosave.restore(shelf.world, shelf.store))
  shelf.findTeams

proc keepLeagues*(shelf: GameShelf; leagues: set[Country]) = shelf.wanted.leagues = leagues
  ## These leagues will be played in the new game.

proc beginNew*(shelf: GameShelf) =
  ## Get ready for the first step of a new game.
  shelf.lookAgain # the player may have put more files there meanwhile
  shelf.wanted.random = shelf.world.random
  shelf.wanted.choices = shelf.store.choices
  shelf.wanted.readOfficial = openOfficial(shelf.folder)
  shelf.world[] = shelf.wanted.setUp[]

proc load*(shelf: GameShelf; step: LoadingStep) = shelf.world.load(shelf.wanted, step)
  ## Do one step of a new game.

proc restore*(shelf: GameShelf; slot: SlotNumber) =
  ## Load a saved game. Raises a `SavedGameError` if that is not possible.
  shelf.world[] = shelf.store.restore(slot)[]
  shelf.findTeams
  if forgottenRecordTransfer in shelf.kept: shelf.world.noteDearestTransfer

proc usualPlaces(): seq[Place] =
  ## Where anybody can begin to look. There is only room for some drives.
  const mostDrives = 8
  result = @[Place(name: tr"Your Home Folder", folder: getHomeDir())]
  let drives = listDrives()
  for drive in drives.toOpenArray(0, min(drives.len, mostDrives) - 1):
    result.add Place(name: tr("Drive {letter}", letter = drive[0]), folder: drive)

proc listPlaces*(shelf: GameShelf): seq[Place] =
  ## Where to look for games of the original first.
  for place in shelf.places:
    if listOriginalGames(place.folder).len > 0: result.add place
  result.add usualPlaces()

proc listDatabasePlaces*(shelf: GameShelf): seq[Place] =
  ## Where to look for a database first.
  if dirExists(shelf.folder): result.add Place(name: tr"Current Folder", folder: shelf.folder)
  result.add usualPlaces()

proc importGame*(shelf: GameShelf; folder: string; game: OriginalGame; into: SlotNumber) =
  ## Keep one of them in a slot, from where it can be restored. The folder stays as it is. Raises a
  ## `SavedGameError` if that is not possible.
  shelf.store.keepOther(into, game.name, readOriginalGame(folder, game, openOfficial(shelf.folder),
                                                    shelf.world.random))

# --- Slots ---
# Let the player choose one of the saved games.

type SavedGame* = object
  ## What the player can go on with.
  slot*: Option[SlotNumber] ## none for the autosave

func warnOfLoss*(heading: string; slot: Slot; isLine = false): Message =
  ## Is the player sure to lose what is in this slot?
  Message(heading: heading, isLine: isLine,
          text: tr("<{name}> will be lost forever. Proceed ?", name = slot.name))

proc ask(display: Display; slots: Slots; title: string; onlyUsed: bool;
         autosave = none(string)): Option[int] =
  ## The target of what the player chooses, if they do. If there is only one it is taken without
  ## asking.
  let slotCount = slots.countIt(it.isUsed or not onlyUsed)
  if slotCount == 0 and autosave.isNone:
    display.tell(Message(heading: title, text: tr"No saved games exist", isLine: true))
    return none(int)
  if slotCount == 1 and autosave.isNone:
    for number, slot in slots:
      if slot.isUsed: return some(int(number))
  display.show(slotsPage(display.lettering, title, slots, onlyUsed, autosave))
  let number = display.ask
  if number == doneTarget: none(int) else: some(number)

proc chooseSlot*(display: Display; slots: Slots; title: string;
                 onlyUsed: bool): Option[SlotNumber] =
  ## A slot, or none.
  display.ask(slots, title, onlyUsed).map(number => SlotNumber(number))

proc chooseGame*(display: Display; slots: Slots; title: string;
                 autosave: Option[string]): Option[SavedGame] =
  ## A game to go on with, or none.
  let number = display.ask(slots, title, onlyUsed = true, autosave)
  if number.isNone: none(SavedGame)
  elif number == some(autosaveTarget): some(SavedGame())
  else: some(SavedGame(slot: some(SlotNumber(number.get))))

proc openGame*(display: Display; shelf: GameShelf; game: SavedGame; heading: string): bool =
  ## Go on with a saved game. False if it cannot be opened, and then the player knows why.
  let name = if game.slot.isSome: shelf.readSlots[game.slot.get].name else: tr"Autosave"
  shelf.store.slot = game.slot
  display.showBusy(Message(heading: heading, isLine: true,
                           text: tr("Restoring <{name}> data", name = name)), noticeableTime)
  result = false
  try:
    if game.slot.isSome: shelf.restore(game.slot.get) else: shelf.restoreAutosave
    result = true
  except SavedGameError as error:
    display.tell(Message(heading: heading, title: name, text: error.msg))
