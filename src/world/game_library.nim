## What the player has brought into the program: databases for new games, and collections of photos,
## of comments on matches and of sounds. All of it is copied, so that it does not matter what
## becomes of the folders that it came from.

import std/[algorithm, options, os, sequtils, strutils, tables]
import ../io/[databases, game_files, official_texts, sealed_files, sound_files]
import ../ui/languages

# --- What is in a folder ---

type
  DataKind* = enum
    databaseData = "Database", photoData = "Photos", commentData = "Commentary"
    soundData = "Sounds"
  FoundData* = array[DataKind, string] ## the folder of each, or ""
  DataNames* = array[DataKind, string] ## what each is called in the library, or ""

const
  (mostFolders, mostDepth) = (300, 3) ## to look into, so that it does not take long
  numberedPhotos = toSeq(1 .. 32).mapIt((align($it, 2, '0') & photoEnding,
                                         olderPhotoStart & $it & photoEnding))
    ## All that the versions for France, Italy and Spain have, and the names of such photos in the
    ## others.

proc has(folder: string; kind: DataKind): bool =
  let files = openGameFiles(folder)
  case kind
  of databaseData: files.missingFiles.len == 0
  of photoData:
    [usualPhotoStart, olderPhotoStart].anyIt(files.findNames(it, photoEnding).len > 0) or
      numberedPhotos.allIt(files.findPath(it[0]).isSome)
  of commentData: files.findCommentary.isSome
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
      depths.add depth + ord(inner.findKind.isNone) # A CD in a ZIP file is no folder of its own.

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
  newerNames = toTable(@{"spurs.pcx": "tottenha.pcx", "west_ha2.pcx": "west_ham.pcx"} &
                       numberedPhotos)
    ## These are what 97/98 calls the photos of two grounds. The pages look for these names.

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
  knownNames: array[DataKind, seq[(uint64, string)]] = [
    @{0x7D50075A20498A5E'u64: "1995-96 English", 0x38CA1B3ECB90031B'u64: "1996-97 English",
      0x93C975868D331D77'u64: "1996-97 English", 0x405602BAE6DD2DAE'u64: "1997-98 English v2.81",
      0xE52F407F602C368A'u64: "1997-98 English v2.81", 0xC50DC722906E7548'u64: "1997-98 English",
      0x965DE09A9D3028A1'u64: "1995-96 Spanish", 0xD0745D6685526B75'u64: "1995-96 Spanish",
      0xDDEDEA533F4830F3'u64: "1995-96 French", 0x8EFC9269823C3B6E'u64: "1995-96 French",
      0x8A5D9075AA72228A'u64: "1996-97 Italian", 0xEA5FE01B2625D04E'u64: "1996-97 Italian",
      0xD815DD6917B95C19'u64: "1997-98 French"},
    @{0xAF7FCF1E23E32313'u64: "1995-96 English", 0x0D1EBA25673C41B1'u64: "1996-97 English",
      0x3302BA1B6A2F980A'u64: "1997-98 English", 0x75177F3EA79BEF0D'u64: "1995-96 Spanish",
      0x5B56849D624F95D1'u64: "1995-96 French", 0xCD9B0DE2B4A4E6AB'u64: "1996-97 Italian"},
    @{0x6EA818C8AE04ABCA'u64: "1995-96 English", 0x937202545AED6F34'u64: "1995-96 English",
      0x1E28D1141B80EBF0'u64: "1996-97 English", 0x19FD3964D4D809ED'u64: "1997-98 English",
      0xF63F7121B003AD84'u64: "1995-96 French", 0x5B4DE415997D7A41'u64: "1996-97 Italian",
      0xF77D5B04023DAFC3'u64: "1997-98 French"},
    @{0xFD2813731A3020DF'u64: "1995-96 & 1996-97 English",
      0xDFCF21FA3D41360F'u64: "1995-96 Spanish",
      0xDB7C6AD94C1B9217'u64: "1995-96 French", 0x602526EB7A0D0D73'u64: "1996-97 Italian"}]
    ## by the checksum of what tells them from others. The database of 96/97 has two, as some copies
    ## have its clubs in another order, and so do those that an import changes. Those without a
    ## version are from v2.93, but v2.81 has the same photos and comments. The Spanish one of 95/96
    ## has its comments in English.
  tellingPhotos = ["gen_1.pcx", "middlesb.pcx", "stadpic1.pcx"]
    ## The photos of 95/96 and 96/97 are the same, but for the ground of Middlesbrough.

proc readTelling(kind: DataKind; folder: string): string =
  ## Enough to know something by: all of the teams, players and managers, but only one photo.
  case kind
  of databaseData: databaseFiles.mapIt(openOfficial(folder)(it)).join
  of photoData:
    let photos = folder.findPhotoFiles
    let telling = tellingPhotos.filterIt(it in photos)
    if telling.len == 0: ""
    else: photos[telling[0]].readIfPossible
  of commentData: openOfficial(folder)(commentaryFile)
  of soundData: sound_files.readTelling(folder)

proc findKnownName*(kind: DataKind; folder: string): Option[string] =
  ## What something in a folder is called; none if it is not from Championship Manager itself.
  let sum = kind.readTelling(folder).checksum
  for (known, name) in knownNames[kind]:
    if known == sum: return some(name)
  none(string)

proc findKnownName*(found: FoundData; kinds: set[DataKind]): Option[string] =
  ## The same for the first one of several kinds, such as a database with photos.
  result = none(string)
  for kind in kinds: return kind.findKnownName(found[kind])

func nameOfficial*(known: string): string = tr("Official {season}", season = known)
  ## What something from Championship Manager itself is called, such as `1997-98 English`.

# --- Library ---
# The program's own folder for all this:
#
#     databases/1997-98/      a folder for each database, and one for each collection
#     photos/1997-98/         of photos
#     comments/1997-98/       of comments on matches
#     sounds/1996-97/         and of sounds
#
# Players may add, rename or delete folders there themselves. What is brought in is written to
# another folder first, so that nothing is ever there by half.

type
  Library* = ref object
    folder: string
  Collection* = object
    ## A database, or some photos, comments or sounds.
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

proc list*(library: Library; kind: DataKind): seq[Collection] =
  ## All databases, or all photos and so on, by name.
  result = @[]
  for folder in library.folderOf(kind).listFolders:
    if folder.has(kind): result.add Collection(name: folder.lastPathPart, folder: folder)

proc listDatabases*(library: Library): seq[Collection] = library.list(databaseData)

proc listAll*(library: Library): seq[LibraryEntry] =
  ## All that there is of each kind.
  result = @[]
  for kind in DataKind:
    for collection in library.list(kind): result.add (kind, collection)

proc find*(library: Library; kind: DataKind; wanted: string): string =
  ## The folder of what has this name, or of the first one, or "".
  let collections = library.list(kind)
  for collection in collections:
    if collection.name == wanted: return collection.folder
  if collections.len > 0: collections[0].folder else: ""

proc findSounds*(library: Library; comments: string): string =
  ## The folder of the sounds that go with the comments in a folder, or "". Those with voices come
  ## first, and of these the ones in the same language.
  let language = if comments == "": english
                 else: openOfficial(comments)(commentaryFile).guessLanguage
  result = ""
  var best = -1
  for folder in library.folderOf(soundData).listFolders:
    let recordings = openRecordings(folder)
    let fit = if recordings.hasSpeeches: 1 + ord(recordings.language == language)
              elif recordings.hasNoises: 0
              else: continue
    if fit > best: (best, result) = (fit, folder)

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
  let files = openGameFiles(folder)
  case entry.kind
  of databaseData:
    concat(@databaseFiles, @olderPlayerFiles, @[thirdPlayerFile], @furtherFiles, @[seasonFile])
      .mapIt(files.findPath(it)).filterIt(it.isSome).mapIt(it.get)
  of photoData: toSeq(folder.findPhotoFiles.values)
  of commentData: (if files.findCommentary.isSome: @[files.findCommentary.get] else: @[])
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
  databaseData.findKnownName(database.folder)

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

proc bringPhotos*(library: Library; name, source: string; tell: TellProgress = nil) =
  let photos = source.findPhotoFiles
  var copied = 0
  library.bring(library.folderOf(photoData, name), folder):
    for name, path in photos:
      path.copyAny(folder / name)
      inc copied
      if tell != nil: tell(copied / photos.len)

proc bringComments*(library: Library; name, source: string) =
  let contents = openOfficial(source)(commentaryFile)
  library.bring(library.folderOf(commentData, name), folder):
    writeFile(folder / commentaryFile, contents)

proc bringSounds*(library: Library; name, source: string; tell: TellProgress = nil) =
  library.bring(library.folderOf(soundData, name), folder): copyRecordings(source, folder, tell)

proc isCopied(kind: DataKind; source, copy: string): bool =
  ## Is all that there is of this kind in a folder in this copy of one? For photos it is enough if
  ## their names and sizes are the same.
  proc measure(folder: string): seq[(string, BiggestInt)] =
    toSeq(folder.findPhotoFiles.pairs).mapIt((it[0], it[1].sizeOfAny)).sorted
  case kind
  of databaseData: raiseAssert "a database is mended first" # See `findDatabase`.
  of photoData: source.measure == copy.measure
  of commentData: openOfficial(source)(commentaryFile) == openOfficial(copy)(commentaryFile)
  of soundData: source.isCopied(copy)

proc findCopy*(library: Library; kind: DataKind; source: string): Option[string] =
  ## What the collection with exactly this is called, if it was brought in.
  for collection in library.list(kind):
    if kind.isCopied(source, collection.folder): return some(collection.name)
  none(string)

# --- Older libraries ---
# Up to version 0.9.3 there was only one of the comments and of the sounds, right in `comments/` and
# `sounds/`, and no name said that something is in English.

func nameNow*(name: string): string =
  ## What a database or a collection with a name from an older library is called now.
  const language = " English"
  for names in knownNames:
    for (_, known) in names:
      if language in known and known.replace(language).nameOfficial == name:
        return known.nameOfficial
  name

proc renew*(library: Library) =
  ## Turn an older library into one as they are now. What cannot be moved stays where it is.
  for (kind, collection) in library.listAll:
    let name = collection.name.nameNow
    if name != collection.name and not library.hasCollection(kind, name):
      try: collection.rename(name)
      except OSError: discard
  for kind in [commentData, soundData]:
    let (folder, moved) = (library.folderOf(kind), library.folder / unfinished)
    if not folder.has(kind): continue
    try:
      let name = kind.findKnownName(folder).map(nameOfficial).get(kind.trName)
      removeDir(moved)
      moveDir(folder, moved)
      createDir(folder)
      moveDir(moved, folder / name)
    except IOError, OSError: discard
