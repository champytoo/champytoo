## The saved games of the port, and new ones, without the original.

import std/[options, os, sequtils]
import ../io/[folder_listing, game_files, official_files]
import ../mode/game_shelf
import ../original_saves/original_folder
import ../sim/football_year
import ../ui/wording
import ../world/[creation, game_store, landmarks, new_people, worlds]
import kept_bugs, own_autosave

type OwnShelf* = ref object of GameShelf
  world: World ## the game that is played; every office has the same
  store: GameStore
  autosave: Autosave
  nextStep*: Option[DayStep] ## of a game that goes on from the autosave
  wanted: NewWorld
  folder: string ## of the files that the game comes with
  places: seq[Place]
  kept: set[Bug]
  useFiles: proc (folder: string) {.gcsafe.}

proc newShelf*(world: World; store: GameStore; folder: string; autosave: Autosave;
               places: seq[Place] = @[]; kept: set[Bug] = {};
               useFiles: proc (folder: string) {.gcsafe.} = nil): OwnShelf =
  ## The world is filled when a game is chosen. A new one goes on with its random numbers. `places`
  ## may have games of the original, whose bugs in creating and restoring a game can be `kept`.
  ## `useFiles` lets everybody else know where the files of the game are to be taken from now on.
  OwnShelf(world: world, store: store, folder: folder, autosave: autosave, places: places,
           wanted: NewWorld(mistakes: kept.inCreation), kept: kept, useFiles: useFiles)

method beginStart(shelf: OwnShelf) = shelf.world.game.isBeingSetUp = true

method readShared(shelf: OwnShelf) = shelf.store.open(openOfficial(shelf.folder))

method endStart(shelf: OwnShelf) = shelf.world.endSetUp

method additions(shelf: OwnShelf): set[StartItem] = newItems

method readFolder(shelf: OwnShelf): string = shelf.folder

method missingFiles(shelf: OwnShelf; folder: string): seq[string] =
  let files = openGameFiles(folder.expandTilde)
  neededFiles.filterIt(files.findPath(it).isNone)

proc lookAgain(shelf: OwnShelf) =
  ## Use what is in the folder now.
  if shelf.useFiles != nil: shelf.useFiles(shelf.folder)

method changeFolder(shelf: OwnShelf; folder: string) =
  let folder = folder.expandTilde.absolutePath.normalizedPath
  for place in shelf.places.mitems:
    if place.folder == shelf.folder: place.folder = folder
  shelf.folder = folder
  shelf.readShared
  shelf.lookAgain

method readSlots(shelf: OwnShelf): Slots =
  result = default(Slots)
  for number, slot in result.mpairs:
    slot = Slot(name: shelf.store.nameOf(number), isUsed: shelf.store.isUsed(number))

method describeAutosave(shelf: OwnShelf): Option[string] =
  let kept = shelf.autosave.find(shelf.store)
  if kept.isSome: some("Autosave " & kept.get.today.shortDate) else: none(string)

proc findTeams(shelf: OwnShelf) =
  ## Look again for the clubs that the rules know: another program may have mixed them up.
  shelf.world.game.findTeams(shelf.world.names, mixesUpClubs = mixedUpClubs in shelf.kept)

method restoreAutosave(shelf: OwnShelf) =
  shelf.nextStep = some(shelf.autosave.restore(shelf.world, shelf.store))
  shelf.findTeams

method choose(shelf: OwnShelf; slot: Option[SlotNumber]) = shelf.store.slot = slot

method nameSlot(shelf: OwnShelf; slot: SlotNumber; name: string) = shelf.store.name(slot, name)

method keepLeagues(shelf: OwnShelf; leagues: set[Country]) = shelf.wanted.leagues = leagues

method readChoices(shelf: OwnShelf): set[GameChoice] = shelf.store.choices

method keepChoices(shelf: OwnShelf; choices: set[GameChoice]) = shelf.store.keepChoices(choices)

method beginLoading(shelf: OwnShelf; isNew: bool) =
  if not isNew: return
  shelf.lookAgain # the player may have put more files there meanwhile
  shelf.wanted.random = shelf.world.random
  shelf.wanted.choices = shelf.store.choices
  shelf.wanted.readOfficial = openOfficial(shelf.folder)
  shelf.world[] = shelf.wanted.setUp[]

method load(shelf: OwnShelf; slot: SlotNumber; step: LoadingStep) =
  ## The slot is only used when the game is saved.
  shelf.world.load(shelf.wanted, step)

method restore(shelf: OwnShelf; slot: SlotNumber) =
  shelf.world[] = shelf.store.restore(slot)[]
  shelf.findTeams
  if forgottenRecordTransfer in shelf.kept: shelf.world.noteDearestTransfer

method listPlaces(shelf: OwnShelf): seq[Place] =
  for place in shelf.places:
    if listOriginalGames(place.folder).len > 0: result.add place
  result.add Place(name: "Your Home Folder", folder: getHomeDir())

method look(shelf: OwnShelf; folder: string): Option[FolderContents] =
  let folder = folder.expandTilde.absolutePath.normalizedPath
  if dirExists(folder):
    some(FolderContents(folder: folder, games: listOriginalGames(folder),
                        folders: listFolders(folder)))
  else: none(FolderContents)

method importGame(shelf: OwnShelf; folder: string; game: OriginalGame; into: SlotNumber) =
  shelf.store.put(into, game.name, readOriginalGame(folder, game, openOfficial(shelf.folder),
                                                    shelf.world.random))

method delete(shelf: OwnShelf; slot: SlotNumber) = shelf.store.delete(slot)
