## The saved games: beginning one, going on with one, and the copy kept in case of an accident.

import std/[monotimes, options, os, sequtils, sugar, times]
import ../../io/[bytes, game_files, sealed_files, stored_values]
import ../../original_saves/original_folder
import ../../sim/[calendar, football_year]
import ../../sim/start/team_intake
import ../../ui/[display, languages, list_pages, menus, page_parts]
import ../../world/[creation, game_store, landmarks, new_people, worlds]
import ../matches/match_host

export SavedGameError, team_intake, menus

# --- Autosave ---
# The game in progress, kept beside the player's own saves in case it ends without being saved.
#
# In a quiet moment, between two steps of a day or before the main menu opens, a copy of the world
# is taken. A file is written from it now and then, beside the game, and when the program ends.
# Among the saved games it is one more to choose from.
#
# While nobody leads a team, the game is saved in its slot again and again. Then it is the file of
# the slot that is written now and then, and this one only when the program ends.
#
# It belongs to the slot of the game. If that holds another save by now the autosave is not
# offered, as saving it would replace that.

type
  Kept* = object
    ## Where the game is, as far as its world does not say so.
    slot: int ## a `SlotNumber`
    name: string ## of the slot
    today*: Date
    step: DayStep ## that comes next
    saved: Option[int] ## the mark of the player's own save
    isSaved: bool ## The player has saved the game since then, or right before.
  Autosave* = ref object
    path: string
    pause, interval: Duration
    copiedAt, writtenAt: MonoTime
    kept: Kept
    world*: Option[WorldCopy] ## as it was then; none before there is a game
  Opened = tuple[kept: Kept; rest: Cursor] ## The rest is the same as the file of a saved game.

const
  signature = "ChampyToo game in progress\n"
  version = 1

proc newAutosave*(path: string; pause = initDuration(seconds = 2);
                  interval = initDuration(minutes = 5)): Autosave =
  ## Between two copies in the course of a day there is a pause, as each takes a moment, and between
  ## two files an interval.
  Autosave(path: path, pause: pause, interval: interval, writtenAt: getMonoTime())

func toFile(kept: Kept; world: WorldCopy): seq[string] =
  ## The contents of the file, in parts.
  result = world.toFile
  result.insert(toStored(kept).withLength)
  result = seal(move result, signature, version)

proc begin(autosave: Autosave; store: GameStore) =
  ## Begin to write the file, beside the game.
  var kept = autosave.kept
  kept.isSaved = store.hasSaved
  let (world, slotFile) = (autosave.world.get, store.pathOf(store.slot.get))
  store.writer.write(autosave.path, proc (): seq[string] =
    kept.saved = markOfFile(slotFile) # which is written by now
    kept.toFile(world))
  autosave.writtenAt = getMonoTime() # also if it fails: the next try is after the interval
  store.hasSaved = false

proc write*(autosave: Autosave; store: GameStore) =
  ## Write the file if there is a game, and first what is still to be saved in its slot. Raises an
  ## `IOError` if that is not possible.
  try: store.finishSaving
  except SavedGameError as error: raise newException(IOError, error.msg)
  if autosave.world.isNone: return
  autosave.begin(store)
  store.writer.finish
  let problem = store.writer.takeProblem(autosave.path)
  if problem != "": raise newException(IOError, problem)

proc isCopyDue*(autosave: Autosave): bool =
  autosave.world.isNone or getMonoTime() - autosave.copiedAt >= autosave.pause

proc copy*(autosave: Autosave; world: World; store: GameStore; step: DayStep) =
  ## Remember a quiet moment, and begin to write a file if it is time to, or if the player has just
  ## saved.
  let slot = store.slot.get
  autosave.world = none(WorldCopy) # so that there are never two of them
  autosave.world = some(world.copy(store.nameOf(slot)))
  autosave.kept = Kept(slot: slot, name: store.nameOf(slot), today: world.game.today.get,
                       step: step)
  autosave.copiedAt = getMonoTime()
  let isDue = autosave.copiedAt - autosave.writtenAt >= autosave.interval
  if store.isWaiting:
    store.hasSaved = false # this copy is later
    if not isDue: return
    store.writeWaiting
    autosave.writtenAt = autosave.copiedAt
  elif isDue or store.hasSaved: autosave.begin(store)

proc open(autosave: Autosave): Opened =
  result.rest = Cursor(data: readFile(autosave.path).openSeal(signature, version))
  readStored(result.rest.takePart, result.kept)

proc forget*(autosave: Autosave) = autosave.world = none(WorldCopy)
  ## The game is over. The file stays, and there is nothing to write until the next game.

proc find*(autosave: Autosave; store: GameStore): Option[Opened] =
  ## What the file has, if there is one that can be read and fits the player's own save.
  result = none(Opened)
  if not fileExists(autosave.path): return
  try:
    let opened = autosave.open
    if opened.kept.slot in SlotNumber.low .. SlotNumber.high and
        markOfFile(store.pathOf(SlotNumber(opened.kept.slot))) == opened.kept.saved:
      result = some(opened)
  except SealError, StoredError, IOError, OSError: discard

func isAhead(opened: sink Opened): bool =
  ## Has the game gone on since the player's own save?
  if opened.kept.isSaved: return false
  opened.kept.saved != some(opened.rest.takeBytes(opened.rest.left).markOf)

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
  GameShelf* = ref object
    world: World ## the game that is played; all parts have the same one
    store*: GameStore
    autosave: Autosave
    nextStep*: Option[DayStep] ## of a game that goes on from the autosave
    wanted: NewWorld
    database: string ## the folder of the one that a new game is made from
    places: seq[string]
    kept: set[Bug]
    additions*: set[StartItem] ## what the first menu offers beyond what the original did
    showsDates*: bool ## of the saved games, which the original did not
    useFiles: proc () {.gcsafe.}

proc newShelf*(world: World; store: GameStore; autosave: Autosave;
               places: seq[string] = @[]; kept: set[Bug] = {};
               useFiles: proc () {.gcsafe.} = nil): GameShelf =
  ## The world is filled when a game is chosen. A new one goes on with its random numbers. `places`
  ## may have games of the original, whose bugs in creating and restoring a game can be `kept`.
  ## `useFiles` lets everybody else know that there may be other photos and comments now.
  GameShelf(world: world, store: store, autosave: autosave, places: places,
            wanted: NewWorld(kept: kept), kept: kept, additions: newItems,
            showsDates: true, useFiles: useFiles)

proc beginStart*(shelf: GameShelf) = shelf.world.game.isBeingSetUp = true
  ## The program begins, and there is no game yet.

proc endStart*(shelf: GameShelf) = shelf.world.endSetUp
  ## A game is there now, and can be played.

proc useDatabase*(shelf: GameShelf; folder: string) = shelf.database = folder
  ## Make the next new game from the database in this folder.

proc openDatabase(shelf: GameShelf): ReadOfficial =
  let folder = shelf.database
  shelf.store.library.open(folder)

proc findFaults*(shelf: GameShelf; leagues: set[Country]): seq[DatabaseFault] =
  ## Why no game with these leagues can be made from the database.
  shelf.openDatabase.findFaults(leagues)

proc lookAgain*(shelf: GameShelf) =
  ## There may be other photos and comments now.
  if shelf.useFiles != nil: shelf.useFiles()

proc readSlots*(shelf: GameShelf): Slots =
  result = default(Slots)
  for number, slot in result.mpairs:
    slot = Slot(name: shelf.store.nameOf(number), isUsed: shelf.store.isUsed(number))
    if shelf.showsDates: slot.date = shelf.store.dateOf(number)

func describe(kept: Kept): Slot = Slot(name: kept.name, date: some(kept.today), isUsed: true)

proc findAutosave*(shelf: GameShelf): Option[Slot] =
  ## What the player can go on with beside the saved games, if there is anything.
  shelf.autosave.find(shelf.store).map(opened => opened.kept.describe)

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
  shelf.wanted.choices = shelf.store.settings.choices
  shelf.wanted.readOfficial = shelf.openDatabase
  shelf.world[] = shelf.wanted.setUp[]

proc load*(shelf: GameShelf; step: LoadingStep) = shelf.world.load(shelf.wanted, step)
  ## Do one step of a new game.

proc restore*(shelf: GameShelf; slot: SlotNumber) =
  ## Load a saved game. Raises a `SavedGameError` if that is not possible.
  shelf.world[] = shelf.store.restore(slot)[]
  shelf.findTeams
  if forgottenRecordTransfer in shelf.kept: shelf.world.noteDearestTransfer

proc findStart*(shelf: GameShelf): string =
  ## Where to look for games of the original first: where there are some, or else at home.
  for place in shelf.places:
    if listOriginalGames(place).len > 0: return place
  getHomeDir()

proc importGame*(shelf: GameShelf; folder: string; game: OriginalGame; into: SlotNumber) =
  ## Keep one of them in a slot, from where it can be restored. The folder stays as it is. Raises a
  ## `SavedGameError` if that is not possible.
  let files = shelf.store.library.openUsual
  shelf.store.keepOther(into, game.name, readOriginalGame(folder, game, files, shelf.world.random))

# --- Slots ---
# Let the player choose one of the saved games.

type SavedGame* = object
  ## What the player can go on with.
  slot*: Option[SlotNumber] ## none for the autosave

func warnOfLoss*(heading: string; slot: Slot; isLine = false): Message =
  ## Is the player sure to lose what is in this slot?
  Message(heading: heading, isLine: isLine,
          text: tr("<{name}> will be lost forever. Proceed ?", name = slot.name))

proc mayReplaceAutosave*(display: Display; shelf: GameShelf; heading: string;
                         givenUp = none(SlotNumber)): bool =
  ## Another game would take the place of the autosave. If that is ahead of the player's own save,
  ## they are asked, unless they have just given up the game in its slot.
  let found = shelf.autosave.find(shelf.store)
  if found.isNone or givenUp == some(SlotNumber(found.get.kept.slot)) or not found.get.isAhead:
    return true
  let name = tr("Autosave of {game}", game = found.get.kept.name)
  display.confirm(warnOfLoss(heading, Slot(name: name)))

proc ask(display: Display; slots: Slots; title: string; onlyUsed: bool;
         autosave = none(Slot); folder = ""): Option[int] =
  ## The target of what the player chooses, if they do. If there is only one it is taken without
  ## asking.
  let choices = slots.listChoices(onlyUsed)
  if choices.len == 0 and autosave.isNone:
    display.tell(Message(heading: title, text: tr"No saved games exist", isLine: true))
    return none(int)
  if choices.len == 1 and autosave.isNone: return some(choices[0])
  var pages = Pages(shown: 1, count: countPages(choices.len, slotsPerPage))
  if not onlyUsed: # begin where there is a free one
    pages.shown = countPages(choices.findIt(not slots[SlotNumber(it)].isUsed) + 1, slotsPerPage)
  var number = doneTarget
  while true:
    display.show(slotsPage(display.lettering, title, slots, choices, pages, autosave,
                           folder))
    number = display.ask
    if number notin [previousSlots, nextSlots]: break
    pages.shown = display.turnPage(pages.shown, pages.count, if number == nextSlots: 1 else: -1)
  if number == doneTarget: none(int) else: some(number)

proc chooseSlot*(display: Display; slots: Slots; title: string;
                 onlyUsed: bool): Option[SlotNumber] =
  ## A slot, or none.
  display.ask(slots, title, onlyUsed).map(number => SlotNumber(number))

proc chooseGame*(display: Display; slots: Slots; title: string; autosave: Option[Slot];
                 folder: string): Option[SavedGame] =
  ## A game to go on with, or none.
  let number = display.ask(slots, title, onlyUsed = true, autosave, folder)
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
