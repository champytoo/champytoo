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
  WorldCopy* = object
    ## A world as it was at one moment, for a file. It takes far less room than the world, and can
    ## be written while the game goes on.
    title: SaveTitle
    values: StoredData

const
  gameSignature = "ChampyToo saved game\n"
  gameVersion = 2
  inOnePiece = 1 ## the version that packed the whole world at once
  partSize = 1_000_000 ## bytes that are packed at once, so that this needs little memory
  startSize = 4096 ## bytes from the start of a file that are more than enough for its title
  complaints: array[SealProblem, Text] = [english"This is not a saved game.",
    english"This game was saved by a later version of the program.",
    english"This saved game is damaged."]

func titleOf(world: World; name: string): SaveTitle =
  result = SaveTitle(name: name, date: world.game.today)
  for country, league in world.game.leagues:
    if league.isPlayed: result.leagues.incl country

func copy*(world: World; name: string): WorldCopy =
  world.needGame
  WorldCopy(title: world.titleOf(name), values: world[].toPieces)

func withLength*(part: string): string =
  ## A part of a file, for `takePart`.
  result.putCount part.len
  result.add part

func takePart*(contents: var Cursor): string = contents.takeBytes(contents.takeCount)

func toFile*(copy: WorldCopy): seq[string] =
  ## A world as the contents of a file, in parts.
  var length: string
  length.putCount copy.values.len
  result = @[toStored(copy.title).withLength, length]
  for part in copy.values.inParts(partSize): result.add pack(part).withLength
  result = seal(move result, gameSignature, gameVersion)

func toSavedGame*(world: World; name: string): string = world.copy(name).toFile.join
  ## The same in one piece.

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
    readStored(contents.takePart, result)

func unpackValues(data: string): string =
  ## What a saved game has behind its title.
  var contents = Cursor(data: data.openSeal(gameSignature, gameVersion))
  discard contents.takePart
  if data.sealedVersion(gameSignature) == inOnePiece: unpack(contents.takeBytes(contents.left))
  else: contents.takeUnpacked(contents.takeCount)

func readSavedGame*(data: string): World =
  ## The world in a saved game. Everything that something in it points to is there.
  result = World()
  explain:
    readStored(data.unpackValues, result[])
    let fault = result.findFault
    if fault != "": raise newException(StoredError, fault)

func cannotSave(): ref SavedGameError =
  newException(SavedGameError, tr("The game could not be saved. Perhaps the disk is full, or " &
                                  "the folder of the saved games is read-only."))

proc save*(world: World; name, path: string) =
  ## Write a game to a file. Raises a `SavedGameError` if that is not possible, and then what was
  ## there before is still there.
  try: replaceFile(path, world.copy(name).toFile)
  except IOError, OSError: raise cannotSave()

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
  folder*: string
  writer*: FileWriter ## for the slots and the autosave
  waiting: Option[WorldCopy] ## what is still to be written into the slot of the game
  titles: array[SlotNumber, SaveTitle] ## of the games in the slots
  slot*: Option[SlotNumber] ## where the game is that is played
  bestManagers*: seq[BestManager] ## of all games, the best first
  settings*: Settings ## as they were kept last
  library*: Library
  hasSaved*: bool ## since somebody looked here

const
  hallFile = "hall-of-fame"
  hallSignature = "ChampyToo hall of fame\n"
  settingsFile = "settings"
  settingsSignature = "ChampyToo settings\n"
  storeVersion = 1

proc readKept[T: enum | set | object](path, signature: string; usual = default(T)): T =
  ## What was kept in a file. If that is missing or no good, everything is as usual.
  result = usual
  if not fileExists(path): return
  try: readStored(readFile(path).openSeal(signature, storeVersion), result)
  except SealError, StoredError, IOError: result = usual

proc readSettings*(folder: string): Settings =
  ## What the player has decided. Before version 0.9 there was a file for each kind.
  if fileExists(folder / settingsFile):
    return readKept[Settings](folder / settingsFile, settingsSignature)
  Settings(
    preferences: readKept[set[Preference]](folder / "preferences", "ChampyToo preferences\n",
                                           usual = Settings().preferences),
    matchSpeed: readKept[MatchSpeed](folder / "match-speed", "ChampyToo match speed\n"),
    crt: readKept[CrtSettings](folder / "crt-look", "ChampyToo look of a CRT\n"),
    photos: (try: readFile(folder / "photo-collection").strip except IOError: ""),
    choices: readKept[set[GameChoice]](folder / "game-options", "ChampyToo game options\n"))

proc keepSettings*(folder: string; settings: sink Settings) =
  ## If the file cannot be written, they last until the program ends.
  try: replaceFile(folder / settingsFile, seal(toStored(settings), settingsSignature, storeVersion))
  except IOError, OSError: discard

proc newGameStore*(folder: string; copy = ""): GameStore =
  ## There can be a `copy` of the original to use beside what the player has brought.
  createDir(folder)
  let settings = readSettings(folder)
  GameStore(folder: folder, settings: settings,
            library: openLibrary(folder / "data", copy))

func unusedName(slot: SlotNumber): string = tr("Unused Game #{slot}", slot = slot)

func pathOf*(store: GameStore; slot: SlotNumber): string =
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

proc keepSettings*(store: GameStore; settings: sink Settings) =
  ## Remember what the player has changed.
  if settings == store.settings: return
  store.settings = settings
  let folder = store.folder
  folder.keepSettings(settings)

proc findPhotos*(store: GameStore): string =
  ## The folder of the photos behind the pages, or "".
  let wanted = store.settings.photos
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
  store.writer.finish # as it may be writing there
  try: world.save(store.nameOf(slot), store.pathOf(slot))
  except SavedGameError:
    world.lastSave = before
    raise
  store.waiting = none(WorldCopy)
  store.titles[slot] = world.titleOf(store.nameOf(slot))
  store.hasSaved = true

proc saveLater*(store: GameStore; world: World) =
  ## Save the game in its slot, but let the file wait for `writeWaiting`. While nobody leads a team
  ## that happens every few seconds, and nobody can look at the slot before it is written.
  let slot = store.slot.get
  world.lastSave = world.game.today
  store.waiting = none(WorldCopy) # so that there are never two of them
  store.waiting = some(world.copy(store.nameOf(slot)))
  store.titles[slot] = world.titleOf(store.nameOf(slot))
  store.hasSaved = true

func isWaiting*(store: GameStore): bool = store.waiting.isSome
  ## Is there a game that is still to be written into its slot?

proc writeWaiting*(store: GameStore) =
  ## Begin to write it, beside the game.
  if store.waiting.isNone: return
  let copy = store.waiting.get
  store.waiting = none(WorldCopy)
  store.writer.write(store.pathOf(store.slot.get), proc (): seq[string] = copy.toFile)

proc checkSlot*(store: GameStore) =
  ## Raises a `SavedGameError` if the slot could not be written beside the game.
  if store.slot.isSome and store.writer.takeProblem(store.pathOf(store.slot.get)) != "":
    raise cannotSave()

proc finishSaving*(store: GameStore) =
  ## Let the slot have all that it should. Raises a `SavedGameError` if that is not possible.
  store.writeWaiting
  store.writer.finish
  store.checkSlot

func toMark(checksum: uint64): int = int(checksum shr 2)
  ## A saved game stores twice the number, so half of the highest one is the most that fits in it.

func markOf*(savedGame: string): int = checksum(savedGame).toMark
  ## A number that is another one if anything in the file is.

proc markOfFile*(path: string): Option[int] =
  ## The same for a saved game in a file; none if there is no such file.
  if fileExists(path): some(checksumOfFile(path).toMark) else: none(int)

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
