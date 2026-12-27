## The saved games of the port, and new ones, without the original.

import std/options
import ../host/original_folder
import ../io/official_files
import ../mode/game_shelf
import ../sim/football_year
import ../ui/wording
import ../world/[creation, game_store, worlds]
import own_autosave

type OwnShelf* = ref object of GameShelf
  world: World ## the game that is played; every office has the same
  store: GameStore
  autosave: Autosave
  nextStep*: Option[DayStep] ## of a game that goes on from the autosave
  wanted: NewWorld
  folder: string ## of the files that the game comes with

proc newShelf*(world: World; store: GameStore; folder: string; autosave: Autosave): OwnShelf =
  ## The world is filled when a game is chosen. A new one goes on with its random numbers.
  OwnShelf(world: world, store: store, folder: folder, autosave: autosave)

method beginStart(shelf: OwnShelf) = shelf.world.game.isBeingSetUp = true

method readShared(shelf: OwnShelf) = shelf.store.open(openOfficial(shelf.folder))

method endStart(shelf: OwnShelf) = shelf.world.endSetUp

method readFolder(shelf: OwnShelf): string = shelf.folder

method changeFolder(shelf: OwnShelf; folder: string) = shelf.folder = folder

method readSlots(shelf: OwnShelf): Slots =
  for number, slot in result.mpairs:
    slot = Slot(name: shelf.store.nameOf(number), isUsed: shelf.store.isUsed(number))

method describeAutosave(shelf: OwnShelf): Option[string] =
  let kept = shelf.autosave.find(shelf.store)
  if kept.isSome: result = some("Autosave " & kept.get.today.shortDate)

method restoreAutosave(shelf: OwnShelf) =
  shelf.nextStep = some(shelf.autosave.restore(shelf.world, shelf.store))

method choose(shelf: OwnShelf; slot: Option[SlotNumber]) = shelf.store.slot = slot

method nameSlot(shelf: OwnShelf; slot: SlotNumber; name: string) = shelf.store.name(slot, name)

method keepLeagues(shelf: OwnShelf; leagues: set[Country]) = shelf.wanted.leagues = leagues

method beginLoading(shelf: OwnShelf; isNew: bool) =
  if not isNew: return
  shelf.wanted.random = shelf.world.random
  shelf.wanted.readOfficial = openOfficial(shelf.folder)
  shelf.world[] = shelf.wanted.setUp[]

method load(shelf: OwnShelf; slot: SlotNumber; step: LoadingStep) =
  ## The slot is only used when the game is saved.
  shelf.world.load(shelf.wanted, step)

method restore(shelf: OwnShelf; slot: SlotNumber) = shelf.world[] = shelf.store.restore(slot)[]

method listOriginalGames(shelf: OwnShelf; folder: string): seq[OriginalGame] =
  listOriginalGames(folder)

method importGame(shelf: OwnShelf; folder: string; game: OriginalGame; into: SlotNumber) =
  shelf.store.put(into, game.name, readOriginalGame(folder, game, openOfficial(shelf.folder),
                                                    shelf.world.random))

method delete(shelf: OwnShelf; slot: SlotNumber) = shelf.store.delete(slot)
