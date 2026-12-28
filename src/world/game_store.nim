## The app's folder with the saved games, and what belongs to no single one of them.

import std/[options, os]
import ../io/[hall_of_fame_file, official_files, sealed_files, stored_values]
import ../sim/manager_tables
import ../ui/start_menu
import saved_games, worlds

type GameStore* = ref object
  folder: string
  names: array[SlotNumber, string] ## which the player gives the slots
  slot*: Option[SlotNumber] ## where the game is that is played
  bestManagers*: seq[BestManager] ## of all games, the best first
  choices*: set[GameChoice] ## for the next new game
  hasSaved*: bool ## since somebody looked here

const
  hallFile = "hall-of-fame"
  choicesFile = "game-options"
  choicesSignature = "ChampyToo game options\n"
  signature = "ChampyToo hall of fame\n"
  version = 1

proc newGameStore*(folder: string): GameStore =
  createDir(folder)
  GameStore(folder: folder)

func unusedName(slot: SlotNumber): string = "Unused Game #" & $slot

func pathOf(store: GameStore; slot: SlotNumber): string =
  store.folder / "game-" & $slot & ".save"

proc isUsed*(store: GameStore; slot: SlotNumber): bool = fileExists(store.pathOf(slot))

func nameOf*(store: GameStore; slot: SlotNumber): string = store.names[slot]

proc name*(store: GameStore; slot: SlotNumber; name: string) = store.names[slot] = name
  ## Let a slot be called so from the next save on.

proc readName(store: GameStore; slot: SlotNumber): string =
  ## One that cannot be read still has to be shown, so that it can be deleted.
  if not store.isUsed(slot): return slot.unusedName
  try: readFile(store.pathOf(slot)).readTitle.name
  except SavedGameError: "Damaged Game #" & $slot

proc readHall(store: GameStore; readOfficial: ReadOfficial): seq[BestManager] =
  ## At first there are those who came with the game, and so again if the file is damaged.
  let path = store.folder / hallFile
  try:
    if fileExists(path):
      readStored(readFile(path).openSeal(signature, version), result)
      return
  except SealError, StoredError: discard
  readOfficial("hiscores.bin").readBestManagers

proc readChoices(store: GameStore): set[GameChoice] =
  ## Without a file, or with a damaged one, everything is as in the original.
  result = {}
  let path = store.folder / choicesFile
  try:
    if fileExists(path): readStored(readFile(path).openSeal(choicesSignature, version), result)
  except SealError, StoredError: result = {}

proc keepChoices*(store: GameStore; choices: set[GameChoice]) =
  ## Remember them for all new games. If that is not possible, they last until the program ends.
  store.choices = choices
  try: replaceFile(store.folder / choicesFile, seal(toStored(choices), choicesSignature, version))
  except IOError, OSError: discard

proc open*(store: GameStore; readOfficial: ReadOfficial) =
  ## Read what is there.
  for slot in SlotNumber.low .. SlotNumber.high: store.names[slot] = store.readName(slot)
  store.bestManagers = store.readHall(readOfficial)
  store.choices = store.readChoices

proc saveHall*(store: GameStore) =
  ## Keep the best managers for the next games.
  replaceFile(store.folder / hallFile, seal(toStored(store.bestManagers), signature, version))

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
  store.hasSaved = true

proc markOfSaved*(store: GameStore; slot: SlotNumber): Option[int] =
  ## A number that is another one if anything else is saved in the slot; none if nothing is. Half of
  ## a whole number is the most that can be stored.
  if store.isUsed(slot): some(int(checksum(readFile(store.pathOf(slot))) shr 2)) else: none(int)

proc put*(store: GameStore; slot: SlotNumber; name: string; world: World) =
  ## Keep a game that comes from elsewhere.
  world.save(name, store.pathOf(slot))
  store.names[slot] = name

proc restore*(store: GameStore; slot: SlotNumber): World = restore(store.pathOf(slot))
  ## The game in a slot. Raises a `SavedGameError` if it is damaged.

proc delete*(store: GameStore; slot: SlotNumber) =
  ## Delete the game in a slot for good.
  removeFile(store.pathOf(slot))
  store.names[slot] = slot.unusedName
