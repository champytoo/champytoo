## The saved games, and what it takes to begin a new one or to go on with one of them.

import std/[options, os]
import ../../io/[folder_listing, game_files, official_files]
import ../../original_saves/original_folder
import ../../sim/football_year
import ../../sim/start/database_faults
import ../../ui/[languages, start_menu, wording]
import ../../world/[creation, game_store, landmarks, new_people, saved_games, worlds]
import ../matches/kept_bugs
import autosave
export SavedGameError, database_faults, start_menu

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
    places: seq[Place]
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

proc restoreAutosave*(shelf: GameShelf) =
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
  shelf.store.put(into, game.name, readOriginalGame(folder, game, openOfficial(shelf.folder),
                                                    shelf.world.random))
