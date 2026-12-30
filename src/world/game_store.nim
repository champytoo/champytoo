## The app's folder with the saved games, and what belongs to no single one of them.

import std/[options, os, strutils]
import ../io/[bytes, game_files, hall_of_fame_file, sealed_files, sound_files, stored_values]
import ../sim/managers/manager_tables
import ../ui/[display, languages, menus]
import game_library, soundness, worlds

export game_library

# --- Saved games ---
# Each is one file: what it is, and then the whole world.
#
# The values in it have names, so a later version of the program can still open it, also if a field
# was added, renamed or removed since then. `docs/CONTRIBUTING.md` says how to do that.

type
  SavedGameError* = object of CatchableError
    ## A saved game cannot be opened. The text is for the player.
  SaveTitle* = object
    ## What a list of saved games shows. It is read without the rest.
    name*: string ## as the player calls it
    date*: Option[Date] ## the day in the game
    leagues*: set[Country] ## that are played

const
  gameSignature = "ChampyToo saved game\n"
  gameVersion = 1
  startSize = 4096 ## bytes from the start of a file that are more than enough for its title
  complaints: array[SealProblem, Text] = [english"This is not a saved game.",
    english"This game was saved by a later version of the program.",
    english"This saved game is damaged."]

func titleOf(world: World; name: string): SaveTitle =
  result = SaveTitle(name: name, date: world.game.today)
  for country, league in world.game.leagues:
    if league.isPlayed: result.leagues.incl country

func toSavedGame*(world: World; name: string): string =
  ## A world as the contents of a file.
  let title = toStored(world.titleOf(name))
  var contents: string
  contents.putCount title.len
  contents.add title
  contents.add pack(toStored(world[]))
  seal(contents, gameSignature, gameVersion)

template explain(body: untyped) =
  ## Tell the player in plain words if the data are no good. The error that they do not hear of says
  ## more to who repairs the program.
  try: body
  except SealError as error:
    raise newException(SavedGameError, complaints[error.problem].tr, error)
  except StoredError as error: raise newException(SavedGameError, complaints[damaged].tr, error)

func readTitle*(data: string): SaveTitle =
  ## What a saved game is. The start of its file is enough, so the rest can be damaged.
  result = SaveTitle()
  explain:
    var contents = data.openStart(gameSignature, gameVersion).contents
    readStored(contents.takeBytes(contents.takeCount), result)

func readSavedGame*(data: string): World =
  ## The world in a saved game. Everything that something in it points to is there.
  result = World()
  explain:
    var contents = Cursor(data: data.openSeal(gameSignature, gameVersion))
    discard contents.takeBytes(contents.takeCount)
    readStored(unpack(contents.takeBytes(contents.left)), result[])
    let fault = result.findFault
    if fault != "": raise newException(StoredError, fault)

proc save*(world: World; name, path: string) =
  ## Write a game to a file. Raises a `SavedGameError` if that is not possible, and then what was
  ## there before is still there.
  let data = world.toSavedGame(name)
  try: replaceFile(path, data)
  except IOError, OSError:
    raise newException(SavedGameError,
                       tr("The game could not be saved. Perhaps the disk is full, or nobody may " &
                          "write to the folder of the saved games."))

proc restore*(path: string): World =
  ## The game in a file. Raises a `SavedGameError` if it is damaged or cannot be read.
  let data = try: readFile(path)
             except IOError as error:
               raise newException(SavedGameError, tr("This saved game cannot be read: {reason}.",
                                                     reason = error.msg))
  readSavedGame(data)

# --- Game store ---
# The folder with the slots for saved games, the best managers of all games, and what the player
# prefers.

type GameStore* = ref object
  folder: string
  titles: array[SlotNumber, SaveTitle] ## of the games in the slots
  slot*: Option[SlotNumber] ## where the game is that is played
  bestManagers*: seq[BestManager] ## of all games, the best first
  choices*: set[GameChoice] ## for the next new game
  preferences*: set[Preference]
  matchSpeed*: MatchSpeed
  crt*: CrtSettings
  photos*: string ## the name of the collection behind the pages; another one if it is not there
  library*: Library
  hasSaved*: bool ## since somebody looked here

const
  hallFile = "hall-of-fame"
  hallSignature = "ChampyToo hall of fame\n"
  choicesFile = "game-options"
  choicesSignature = "ChampyToo game options\n"
  preferencesFile = "preferences"
  preferencesSignature = "ChampyToo preferences\n"
  speedFile = "match-speed"
  speedSignature = "ChampyToo match speed\n"
  crtFile = "crt-look"
  crtSignature = "ChampyToo look of a CRT\n"
  photosFile = "photo-collection"
  storeVersion = 1

proc readKept[T: enum | set | object](path, signature: string): T =
  ## What was kept in a file. If that is missing or no good, everything is as usual.
  result = default(T)
  if not fileExists(path): return
  try: readStored(readFile(path).openSeal(signature, storeVersion), result)
  except SealError, StoredError, IOError: result = default(T)

proc keepFile[T: enum | set | object](path, signature: string; value: T) =
  ## If the file cannot be written, they last until the program ends.
  try: replaceFile(path, seal(toStored(value), signature, storeVersion))
  except IOError, OSError: discard

proc readLine(path: string): string =
  ## The text in a file, or "" if there is none.
  try: (if fileExists(path): readFile(path).strip else: "")
  except IOError: ""

proc newGameStore*(folder: string; copy = ""): GameStore =
  ## There can be a `copy` of the original to use beside what the player has brought.
  createDir(folder)
  GameStore(folder: folder,
            preferences: readKept[set[Preference]](folder / preferencesFile, preferencesSignature),
            matchSpeed: readKept[MatchSpeed](folder / speedFile, speedSignature),
            crt: readKept[CrtSettings](folder / crtFile, crtSignature),
            photos: readLine(folder / photosFile), library: openLibrary(folder / "data", copy))

func unusedName(slot: SlotNumber): string = tr("Unused Game #{slot}", slot = slot)

func pathOf(store: GameStore; slot: SlotNumber): string =
  store.folder / "game-" & $slot & ".save"

proc isUsed*(store: GameStore; slot: SlotNumber): bool = fileExists(store.pathOf(slot))

func nameOf*(store: GameStore; slot: SlotNumber): string = store.titles[slot].name

func dateOf*(store: GameStore; slot: SlotNumber): Option[Date] = store.titles[slot].date
  ## The day in the game that is saved in a slot.

proc name*(store: GameStore; slot: SlotNumber; name: string) = store.titles[slot].name = name
  ## Let a slot be called so from the next save on.

proc readTitle(store: GameStore; slot: SlotNumber): SaveTitle =
  ## One that cannot be read still has to be shown, so that it can be deleted.
  if not store.isUsed(slot): return SaveTitle(name: slot.unusedName)
  try: store.pathOf(slot).readStart(startSize).readTitle
  except SavedGameError, IOError: SaveTitle(name: tr("Damaged Game #{slot}", slot = slot))

proc readHall(store: GameStore; readOfficial: ReadOfficial): seq[BestManager] =
  ## At first there are those who came with the game, and so again if the file is no good.
  let path = store.folder / hallFile
  try:
    if fileExists(path):
      readStored(readFile(path).openSeal(hallSignature, storeVersion), result)
      return
  except SealError, StoredError, IOError: discard
  readOfficial(oldHallFile).readBestManagers

proc keepChoices*(store: GameStore; choices: set[GameChoice]) =
  ## Remember them for all new games.
  store.choices = choices
  keepFile(store.folder / choicesFile, choicesSignature, choices)

proc keepPreferences*(store: GameStore; display: Display) =
  ## Remember what the player has changed on the display.
  if display.preferences != store.preferences:
    store.preferences = display.preferences
    keepFile(store.folder / preferencesFile, preferencesSignature, store.preferences)
  if display.matchSpeed != store.matchSpeed:
    store.matchSpeed = display.matchSpeed
    keepFile(store.folder / speedFile, speedSignature, store.matchSpeed)
  if display.crt != store.crt:
    store.crt = display.crt
    keepFile(store.folder / crtFile, crtSignature, store.crt)

func usePreferences*(display: Display; store: GameStore) =
  ## Let the display be as the player wanted it the last time.
  display.preferences = store.preferences
  display.matchSpeed = store.matchSpeed
  display.crt = store.crt

proc keepPhotos*(store: GameStore; name: string) =
  ## Have the photos of this collection behind the pages from now on.
  store.photos = name
  try: replaceFile(store.folder / photosFile, name)
  except IOError, OSError: discard

proc findPhotos*(store: GameStore): string =
  ## The folder of the photos behind the pages, or "".
  let wanted = store.photos
  store.library.findPhotos(wanted)

proc findSounds*(store: GameStore): set[Preference] =
  ## Which sounds there are.
  result = {}
  let folder = store.library.findSounds
  if folder == "": return
  let recordings = openRecordings(folder)
  if recordings.hasNoises: result.incl crowdSounds
  if recordings.hasSpeeches: result.incl spokenComments
  if recordings.hasExtras: result.incl extraComments

proc open*(store: GameStore) =
  ## Read what is there.
  for slot in SlotNumber.low .. SlotNumber.high: store.titles[slot] = store.readTitle(slot)
  store.bestManagers = store.readHall(store.library.openUsual)
  store.choices = readKept[set[GameChoice]](store.folder / choicesFile, choicesSignature)

proc saveHall*(store: GameStore) =
  ## Keep the best managers for the next games.
  replaceFile(store.folder / hallFile,
              seal(toStored(store.bestManagers), hallSignature, storeVersion))

proc enter*(store: GameStore; people: seq[BestManager]) =
  ## Give people the places among the best managers that they have earned.
  store.bestManagers = store.bestManagers.rankBest(people)
  try: store.saveHall
  except IOError, OSError: discard # the next one is written with all of them

proc save*(store: GameStore; world: World) =
  ## Save the game in its slot. Raises a `SavedGameError` if that is not possible.
  let slot = store.slot.get
  let before = world.lastSave
  world.lastSave = world.game.today
  try: world.save(store.nameOf(slot), store.pathOf(slot))
  except SavedGameError:
    world.lastSave = before
    raise
  store.titles[slot] = world.titleOf(store.nameOf(slot))
  store.hasSaved = true

func markOf*(savedGame: string): int = int(checksum(savedGame) shr 2)
  ## A number that is another one if anything in the file is. Half of a whole number is the most
  ## that can be stored.

proc markOfSaved*(store: GameStore; slot: SlotNumber): Option[int] =
  ## The same for the game in a slot; none if there is none.
  if store.isUsed(slot): some(readFile(store.pathOf(slot)).markOf) else: none(int)

proc keepOther*(store: GameStore; slot: SlotNumber; name: string; world: World) =
  ## Keep a game that comes from elsewhere.
  world.save(name, store.pathOf(slot))
  store.titles[slot] = world.titleOf(name)

proc restore*(store: GameStore; slot: SlotNumber): World = restore(store.pathOf(slot))
  ## The game in a slot. Raises a `SavedGameError` if that is not possible.

proc delete*(store: GameStore; slot: SlotNumber) =
  ## Delete the game in a slot for good.
  removeFile(store.pathOf(slot))
  store.titles[slot] = SaveTitle(name: slot.unusedName)
