## What the player has brought into the program: databases for new games, collections of photos, the
## comments on matches, and sounds. All of it is copied, so that it does not matter what becomes of
## the folders that it came from.

import std/[options, os, sequtils, strutils]
import ../io/[game_files, sound_files]
import ../sim/start/entries

# --- What is in a folder ---

type
  DataKind* = enum
    databaseData = "Database", photoData = "Photos", commentData = "Commentary Text"
    soundData = "Sounds"
  FoundData* = array[DataKind, string] ## the folder of each, or ""

const
  photoEnding = ".pcx"
  usualPhotoStart = "gen_" ## of those that can be behind any page
  (mostFolders, mostDepth) = (300, 3) ## to look into, so that it does not take long

proc has(folder: string; kind: DataKind): bool =
  let files = openGameFiles(folder)
  case kind
  of databaseData: files.missingFiles.len == 0
  of photoData: files.findNames(usualPhotoStart, photoEnding).len > 0
  of commentData: files.findPath(commentaryFile).isSome
  of soundData: folder.openRecordings.hasNoises or folder.openRecordings.hasSpeeches

proc isAboveHome(folder: string): bool =
  ## Is the player's own folder in this one, or is it that? Nobody wants all of it to be searched,
  ## and a Mac would ask for each of the folders with documents, music and so on.
  let home = getHomeDir().normalizedPath
  home == folder.normalizedPath or home.isRelativeTo(folder.normalizedPath)

proc findData*(folder: string): FoundData =
  ## What there is in a folder, or else in the folders within it. Those nearest to it count.
  result = default(FoundData)
  var (folders, depths, next) = (@[folder], @[0], 0)
  while next < min(folders.len, mostFolders):
    let (current, depth) = (folders[next], depths[next])
    inc next
    for kind, found in result.mpairs:
      if found == "" and current.has(kind): found = current
    if result.allIt(it != "") or depth == mostDepth or folder.isAboveHome: continue
    for inner in current.listFolders:
      folders.add inner
      depths.add depth + 1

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
    copy: string
      ## A copy of the original that is used beside it, for whoever works on the program; or "".
  Collection* = object
    ## A database, or some photos.
    name*, folder*: string
  DataFile* = tuple[name, contents: string]

const
  folderNames: array[DataKind, string] = ["databases", "photos", "comments", "sounds"]
  unfinished = "unfinished"
  forbidden = {'\0' .. '\31', '/', '\\', ':', '*', '?', '"', '<', '>', '|'}
    ## Some system does not allow these in the name of a folder.

func openLibrary*(folder: string; copy = ""): Library = Library(folder: folder, copy: copy)

func mainFolder*(library: Library): string =
  ## Where the player finds the files that the program uses.
  if library.copy != "": library.copy else: library.folder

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
  for folder in @[library.copy] & library.folderOf(kind).listFolders:
    if folder != "" and folder.has(kind):
      result.add Collection(name: folder.lastPathPart, folder: folder)

proc listDatabases*(library: Library): seq[Collection] = library.list(databaseData)

proc listPhotos*(library: Library): seq[Collection] = library.list(photoData)

proc find(library: Library; kind: DataKind): string =
  ## The folder of what there is only one of, or "".
  result = ""
  for folder in [library.folderOf(kind), library.copy]:
    if folder != "" and folder.has(kind): return folder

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

proc bringPhotos*(library: Library; name, source: string) =
  ## Copy all photos of a folder, and the picture of the pitch.
  let files = openGameFiles(source)
  library.bring(library.folderOf(photoData, name), folder):
    for file in files.findNames("", photoEnding) & files.findNames(pitchFile, ""):
      copyFile(files.findPath(file).get, folder / file)

proc bringComments*(library: Library; source: string) =
  let contents = openOfficial(source)(commentaryFile)
  library.bring(library.folderOf(commentData), folder):
    writeFile(folder / commentaryFile, contents)

proc bringSounds*(library: Library; source: string) =
  let list = openGameFiles(source).findPath(soundList)
  library.bring(library.folderOf(soundData), folder):
    if list.isSome: copyFile(list.get, folder / soundList)
    for name in soundFolders:
      let inner = source.findInner(name)
      if inner != "": copyDir(inner, folder / name)
