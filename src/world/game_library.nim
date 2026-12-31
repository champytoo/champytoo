## What the player has brought into the program: databases for new games, collections of photos, the
## comments on matches, and sounds. All of it is copied, so that it does not matter what becomes of
## the folders that it came from.

import std/[algorithm, options, os, sequtils, strutils, tables]
import ../io/[databases, game_files, sealed_files, sound_files]
import ../sim/start/entries

# --- What is in a folder ---

type
  DataKind* = enum
    databaseData = "Database", photoData = "Photos", commentData = "Commentary Text"
    soundData = "Sounds"
  FoundData* = array[DataKind, string] ## the folder of each, or ""

const (mostFolders, mostDepth) = (300, 3)
  ## to look into, so that it does not take long

proc has(folder: string; kind: DataKind): bool =
  let files = openGameFiles(folder)
  case kind
  of databaseData: files.missingFiles.len == 0
  of photoData:
    [usualPhotoStart, olderPhotoStart].anyIt(files.findNames(it, photoEnding).len > 0)
  of commentData: files.findPath(commentaryFile).isSome
  of soundData: folder.openRecordings.hasNoises or folder.openRecordings.hasSpeeches

proc isAboveHome(folder: string): bool =
  ## Is the player's own folder in this one, or is it that? Nobody wants all of it to be searched,
  ## and a Mac would ask for each of the folders with documents, music and so on.
  let home = getHomeDir().normalizedPath
  home == folder.normalizedPath or home.isRelativeTo(folder.normalizedPath)

iterator walkNear(folder: string): string =
  ## A folder and those within it, the nearest first.
  var (folders, depths, next) = (@[folder], @[0], 0)
  while next < min(folders.len, mostFolders):
    let (current, depth) = (folders[next], depths[next])
    inc next
    yield current
    if depth == mostDepth or folder.isAboveHome: continue
    for inner in current.listFolders:
      folders.add inner
      depths.add depth + 1

proc findData*(folder: string): FoundData =
  ## What there is in a folder, or else in the folders within it. Those nearest to it count.
  result = default(FoundData)
  for current in folder.walkNear:
    for kind, found in result.mpairs:
      if found == "" and current.has(kind): found = current
    if result.allIt(it != ""): return

proc findMissing*(folder: string): seq[string] =
  ## The files that are missing for a database of which only a part is there, in a folder or in
  ## those within it.
  result = @[]
  for current in folder.walkNear:
    let missing = openGameFiles(current).missingFiles
    if missing.len in 1 ..< databaseFiles.len: return missing

# --- Photos ---

const
  groundFolder = "stadpics" ## where 95/96 and 96/97 have the photos of the grounds
  newerNames = {"spurs.pcx": "tottenha.pcx", "west_ha2.pcx": "west_ham.pcx"}.toTable
    ## what 97/98 calls the photos of two grounds. The pages look for these names.

proc findPhotoFiles(folder: string): Table[string, string] =
  ## Where all photos of a folder and the picture of the pitch are, by their names in the library.
  result = initTable[string, string]()
  let grounds = folder.listFolders.filterIt(cmpIgnoreCase(it.lastPathPart, groundFolder) == 0)
  for place in folder & grounds:
    let files = openGameFiles(place)
    for file in files.findNames("", photoEnding) & files.findNames(pitchFile, ""):
      discard result.hasKeyOrPut(newerNames.getOrDefault(file, file), files.findPath(file).get)

# --- Known files ---
# The files of Championship Manager itself, so that nobody has to give them a name.

const
  knownDatabases = {
    0x7D50075A20498A5E'u64: "1995-96", 0x38CA1B3ECB90031B'u64: "1996-97",
    0x405602BAE6DD2DAE'u64: "1997-98 v2.81", 0xE52F407F602C368A'u64: "1997-98 v2.81",
    0xC50DC722906E7548'u64: "1997-98"}
    ## by the checksum of the teams, players and managers together. That of v2.81 has a second one,
    ## as an import moves two of its clubs. The last one is that of v2.93.
  knownPhotos = {0x3302BA1B6A2F980A'u64: "1997-98", 0x0D1EBA25673C41B1'u64: "1996-97",
                 0xAF7FCF1E23E32313'u64: "1995-96"}
    ## by that of the first one of these which is there
  tellingPhotos = ["gen_1.pcx", "middlesb.pcx"]
    ## The photos of 95/96 and 96/97 are the same, but for the ground of Middlesbrough.

proc findKnownName*(found: FoundData; kinds: set[DataKind]): Option[string] =
  ## What a database is called, or if there is none, a collection of photos; none if it is not from
  ## Championship Manager itself.
  var (contents, names) = ("", @knownDatabases)
  if databaseData in kinds:
    let read = openOfficial(found[databaseData])
    for file in databaseFiles: contents.add read(file)
  else:
    let photos = found[photoData].findPhotoFiles
    let telling = tellingPhotos.filterIt(it in photos)
    if telling.len > 0:
      contents = photos[telling[0]].parentDir.openGameFiles.readIfPossible(telling[0])
    names = @knownPhotos
  let sum = contents.checksum
  for (known, name) in names:
    if known == sum: return some(name)
  none(string)

# --- Library ---
# The program's own folder for all this:
#
#     databases/1997-98/      a folder for each database
#     photos/1997-98/         and one for each collection of photos
#     comments/ and sounds/   only one of each
#
# Players may add, rename or delete folders there themselves. What is brought in is written to
# another folder first, so that nothing is ever there by half.

type
  Library* = ref object
    folder: string
  Collection* = object
    ## A database, or some photos.
    name*, folder*: string
  LibraryEntry* = tuple[kind: DataKind; found: Collection]
  DataFile* = tuple[name, contents: string]

const
  folderNames: array[DataKind, string] = ["databases", "photos", "comments", "sounds"]
  unfinished = "unfinished"
  forbidden = {'\0' .. '\31', '/', '\\', ':', '*', '?', '"', '<', '>', '|'}
    ## Some system does not allow these in the name of a folder.

func openLibrary*(folder: string): Library = Library(folder: folder)

func ownFolder*(library: Library): string = library.folder
  ## Where all is that the player has brought.

func toFolderName*(name: string): string =
  ## A name that a folder can have on any system, as close as possible to one that somebody typed.
  result = name
  for letter in result.mitems:
    if letter in forbidden: letter = '-'
  result = result.strip(chars = {' ', '.'})

func folderOf(library: Library; kind: DataKind; name = ""): string =
  result = library.folder / folderNames[kind]
  if name != "": result = result / name

proc hasCollection*(library: Library; kind: DataKind; name: string): bool =
  dirExists(library.folderOf(kind, name))

proc list(library: Library; kind: DataKind): seq[Collection] =
  ## All databases, or all photos, by name.
  result = @[]
  for folder in library.folderOf(kind).listFolders:
    if folder.has(kind): result.add Collection(name: folder.lastPathPart, folder: folder)

proc listDatabases*(library: Library): seq[Collection] = library.list(databaseData)

proc listPhotos*(library: Library): seq[Collection] = library.list(photoData)

proc find(library: Library; kind: DataKind): string =
  ## The folder of what there is only one of, or "".
  let folder = library.folderOf(kind)
  if folder.has(kind): folder else: ""

proc listAll*(library: Library): seq[LibraryEntry] =
  ## All that there is of each kind. The comments and the sounds have no name.
  result = @[]
  for kind in DataKind:
    if kind in {databaseData, photoData}:
      for collection in library.list(kind): result.add (kind, collection)
    elif library.find(kind) != "": result.add (kind, Collection(folder: library.find(kind)))

proc findSounds*(library: Library): string = library.find(soundData)

proc findPhotos*(library: Library; wanted: string): string =
  ## The folder of the photos with this name, or of the first ones, or "".
  let photos = library.listPhotos
  for collection in photos:
    if collection.name == wanted: return collection.folder
  if photos.len > 0: photos[0].folder else: ""

proc open*(library: Library; database: string): ReadOfficial =
  ## The files of the database in a folder, with the comments on matches that the player has
  ## brought.
  let (files, comments) = (openOfficial(database), library.find(commentData))
  if comments == "": return files
  let commentFiles = openOfficial(comments)
  result = proc (name: string): string {.gcsafe.} =
    if name == commentaryFile: commentFiles(name) else: files(name)

proc openUsual*(library: Library): ReadOfficial =
  ## The same with the first database for 1997, which knows most about the games of the original, or
  ## with any other one.
  result = library.open("")
  let databases = library.listDatabases
  if databases.len > 0: result = library.open(databases[0].folder)
  for database in databases:
    let files = library.open(database.folder)
    if files.readSeason == usualSeason: return files

proc countPhotos*(collection: Collection): int =
  openGameFiles(collection.folder).findNames("", photoEnding).len

proc rename*(collection: Collection; name: string) =
  ## Whatever had the new name before is gone then. Raises an `OSError` if that is not possible.
  let target = collection.folder.parentDir / name
  if cmpIgnoreCase(name, collection.name) != 0:
    removeDir(target)
    moveDir(collection.folder, target)
  else: # That can be the same folder already, and then not every system would change its letters.
    moveDir(collection.folder, target & unfinished)
    moveDir(target & unfinished, target)

proc delete*(collection: Collection) = removeDir(collection.folder)
  ## Raises an `OSError` if that is not possible.

proc listFiles(entry: LibraryEntry): seq[string] =
  ## Where the files of this kind are. A folder can have others too, if players put them there
  ## themselves.
  let folder = entry.found.folder
  proc find(names: varargs[string]): seq[string] =
    let files = openGameFiles(folder)
    result = @[]
    for name in names:
      let path = files.findPath(name)
      if path.isSome: result.add path.get
  case entry.kind
  of databaseData: find(concat(@databaseFiles, @olderPlayerFiles, @furtherFiles, @[seasonFile]))
  of photoData: toSeq(folder.findPhotoFiles.values)
  of commentData: find(commentaryFile)
  of soundData: folder.listRecordings

template bring(library: Library; target: string; newFolder, fill: untyped) =
  ## Replace a folder with one that `fill` writes. What was there stays if that fails, for example
  ## because the disk is full: then this raises an `IOError` or an `OSError`.
  let newFolder = library.folder / unfinished
  removeDir(newFolder) # in case that the program was stopped the last time
  createDir(newFolder)
  try: fill
  except IOError, OSError:
    removeDir(newFolder)
    raise
  createDir(target.parentDir)
  removeDir(target)
  moveDir(newFolder, target)

proc keepDatabase*(library: Library; name: string; files: openArray[DataFile]) =
  let files = @files
  library.bring(library.folderOf(databaseData, name), folder):
    for (file, contents) in files: writeFile(folder / file.toUpperAscii, contents)

proc duplicate*(library: Library; database: Collection; name: string): Collection =
  ## Copy a database to another name. Raises an `IOError` or an `OSError` if that is not possible.
  result = Collection(name: name, folder: library.folderOf(databaseData, name))
  library.bring(result.folder, folder):
    for path in (databaseData, database).listFiles:
      copyFile(path, folder / path.extractFilename.toUpperAscii)

proc findKnownName*(database: Collection): Option[string] =
  ## The same for a database that was brought in.
  var found = default(FoundData)
  found[databaseData] = database.folder
  found.findKnownName({databaseData})

proc isOnlyOriginal*(library: Library; database: Collection): bool =
  ## Is it a database of Championship Manager itself that nobody has changed, and are all others
  ## different from it?
  let name = database.findKnownName
  name.isSome and library.listDatabases.countIt(it.findKnownName == name) == 1

proc findDatabase*(library: Library; files: openArray[DataFile]): Option[string] =
  ## What the database with exactly these files is called, if it was brought in.
  let files = @files
  for folder in library.folderOf(databaseData).listFolders:
    let there = openOfficial(folder)
    if files.allIt(there(it.name) == it.contents): return some(folder.lastPathPart)
  none(string)

proc countBytes*(entry: LibraryEntry): BiggestInt =
  ## How large it is, as far as its files can be read.
  result = 0
  for path in entry.listFiles:
    try: result += getFileSize(path)
    except OSError: discard

proc bringPhotos*(library: Library; name, source: string) =
  library.bring(library.folderOf(photoData, name), folder):
    for name, path in source.findPhotoFiles: copyFile(path, folder / name)

proc findCollection*(library: Library; source: string): Option[string] =
  ## What the collection with exactly these photos is called, if it was brought in. It is enough if
  ## their names and sizes are the same.
  proc measure(folder: string): seq[(string, BiggestInt)] =
    toSeq(folder.findPhotoFiles.pairs).mapIt((it[0], it[1].getFileSize)).sorted
  let wanted = source.measure
  for folder in library.folderOf(photoData).listFolders:
    if folder.measure == wanted: return some(folder.lastPathPart)
  none(string)

proc bringComments*(library: Library; source: string) =
  let contents = openOfficial(source)(commentaryFile)
  library.bring(library.folderOf(commentData), folder):
    writeFile(folder / commentaryFile, contents)

proc hasComments*(library: Library; source: string): bool =
  let copied = library.folderOf(commentData)
  copied.has(commentData) and
    openOfficial(copied)(commentaryFile) == openOfficial(source)(commentaryFile)

proc bringSounds*(library: Library; source: string) =
  library.bring(library.folderOf(soundData), folder): copyRecordings(source, folder)

proc hasSounds*(library: Library; source: string): bool =
  isCopied(source, library.folderOf(soundData))
