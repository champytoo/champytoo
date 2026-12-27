## The saved games of the port, and new ones, without the original.

import ../host/[original_folder, sentences]
import ../io/official_files
import ../mode/game_shelf
import ../world/[creation, game_store, worlds]

type OwnShelf = ref object of GameShelf
  world: World ## the game that is played; every office has the same
  store: GameStore
  wanted: NewWorld
  folder: string ## of the files that the game comes with

proc newShelf*(world: World; store: GameStore; folder: string): GameShelf =
  ## The world is filled when a game is chosen. A new one goes on with its random numbers.
  OwnShelf(world: world, store: store, folder: folder)

method beginStart(shelf: OwnShelf) = shelf.world.game.isBeingSetUp = true

method readShared(shelf: OwnShelf) = shelf.store.open(openOfficial(shelf.folder))

method endStart(shelf: OwnShelf) = shelf.world.endSetUp

method readFolder(shelf: OwnShelf): string = shelf.folder

method changeFolder(shelf: OwnShelf; folder: string) = shelf.folder = folder

method readSlots(shelf: OwnShelf): Slots =
  for number, slot in result.mpairs:
    slot = Slot(name: shelf.store.nameOf(number), isUsed: shelf.store.isUsed(number))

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
  let commentary = openOfficial(shelf.folder)(commentaryFile)
  shelf.store.put(into, game.name,
                  readOriginalGame(folder, game, commentary, shelf.world.random))

method delete(shelf: OwnShelf; slot: SlotNumber) = shelf.store.delete(slot)
