## The files of the player's copy of the game, and the folders of the computer. They are only ever
## read. Wherever a folder is meant, it can also be an archive, or a folder in one.

import std/[algorithm, options, os, sequtils, strutils, tables]
import archives, databases
import ../sim/start/entries

export archives

# --- Files of a folder ---

type GameFiles* = object
  paths: Table[string, string] ## the path of each file by its name in lower case

proc openGameFiles*(folder: string): GameFiles =
  result = GameFiles()
  for (file, isFolder) in folder.walkFolder:
    if not isFolder: result.paths[file.extractFilename.toLowerAscii] = file

func findNames*(files: GameFiles; start, ending: string): seq[string] =
  ## All files whose names begin and end so, in small letters.
  result = @[]
  for name in files.paths.keys:
    if name.startsWith(start) and name.endsWith(ending): result.add name

func findPath*(files: GameFiles; name: string): Option[string] =
  ## Where the file with this name is, in small or large letters.
  let name = name.toLowerAscii
  if name in files.paths: some(files.paths[name]) else: none(string)

proc readIfPossible*(path: string): string =
  ## What is in a file that the program can do without: nothing if it cannot be read.
  try: path.readAny except IOError: ""

proc readIfPossible*(files: GameFiles; name: string): string =
  ## The same with one that may not be there.
  let path = files.findPath(name)
  if path.isSome: path.get.readIfPossible else: ""

# --- Official files ---
# The files that the game comes with, wherever they are and in whatever letters their names are.
# Some have something of the program's own to stand in for them, so that other databases can be
# played without them.

type ReadOfficial* = proc (name: string): string {.gcsafe.}
  ## Get the contents of a file, such as `players.db1`.

const
  (teamFile*, playerFile*, managerFile*) = ("tmdata.db1", "players.db1", "mgdata.db1")
  databaseFiles* = [teamFile, playerFile, managerFile]
  commentaryFile* = "eng_mtch.txt"
  olderCommentaryFile = "mtchdsc1.txt" ## in the versions before 2.93
  foreignCommentary = "_mtch.txt" ## the end of its name in other languages, such as `fre_mtch.txt`
  ownCommentary* = staticRead("../../assets/match_comments.txt")
  careerFile* = "plhist98.bin"
  (extraNamesFile*, oldHallFile*) = ("exnmes.txt", "hiscores.bin")
  seasonFile* = "season.txt"
    ## In which season a game begins, for databases of others: `2026 2002`, where the second one is
    ## how the files write the first.
  olderCareerFile* = "plhist.bin" ## in the versions before
  furtherFiles* = [careerFile, olderCareerFile, extraNamesFile, oldHallFile]
    ## of a database, which can do without them
  pitchFile* = "pitch.gfx" ## a picture
  photoEnding* = ".pcx"
  (usualPhotoStart*, olderPhotoStart*) = ("gen_", "stadpic")
    ## of the photos that can be behind any page, and of those in the versions before
  noCareers = "\0\0" ## how many there are

func standIn(name: string): Option[string] =
  ## What a file has that is missing: comments in the program's own words, or no entries.
  case name
  of commentaryFile: some(ownCommentary)
  of careerFile, olderCareerFile: some(noCareers)
  of extraNamesFile, oldHallFile, seasonFile: some("")
  else: none(string)

func hasOlderPlayers(files: GameFiles): bool =
  ## Are the players in the two files that the versions before had?
  files.findPath(playerFile).isNone and
    olderPlayerFiles.allIt(files.findPath(it).isSome)

func findCommentary*(files: GameFiles): Option[string] =
  ## Where the comments on matches are.
  result = none(string)
  for name in @[commentaryFile, olderCommentaryFile] & files.findNames("", foreignCommentary):
    result = files.findPath(name)
    if result.isSome: return

func missingFiles*(files: GameFiles): seq[string] =
  ## What a folder lacks for a new game: the teams, the players or the managers.
  result = databaseFiles.filterIt(files.findPath(it).isNone)
  if files.hasOlderPlayers: result.keepItIf(it != playerFile)

proc readPart(path, name: string): string =
  ## One of the files. If a part of a database cannot be read, that raises a `DatabaseError`.
  try: path.readAny
  except IOError:
    if name == commentaryFile: raise
    raise (ref DatabaseError)(msg: "this file cannot be read: " & path, problem: noDatabase)

proc openOfficial*(folder: string): ReadOfficial =
  ## The files in a folder.
  let files = openGameFiles(folder)
  func pathOf(name: string): string = files.findPath(name).get
  result = proc (name: string): string {.gcsafe.} =
    let path = if name == commentaryFile: files.findCommentary else: files.findPath(name)
    if path.isSome: return path.get.readPart(name)
    if name == playerFile and files.hasOlderPlayers:
      let parts = (@olderPlayerFiles & thirdPlayerFile).filterIt(files.findPath(it).isSome)
      return parts.mapIt(pathOf(it).readPart(name)).foldl(joinDatabases(a, b))
    let ours = name.standIn
    if ours.isNone: raise newException(IOError, "there is no " & name & " in " & folder)
    ours.get

func toSeasonFile*(season: DatabaseSeason): string = $season.first & " " & $season.inFiles & "\n"

proc readSeason*(readOfficial: ReadOfficial): DatabaseSeason =
  ## When a game from these files begins: in 1997, if they do not say anything else that is
  ## possible.
  let words = readOfficial(seasonFile).splitWhitespace
  result = usualSeason
  if words.len != 2: return
  try: result = DatabaseSeason(first: words[0].parseInt, inFiles: words[1].parseInt)
  except ValueError: return
  if result.first notin possibleSeasons or result.inFiles notin possibleSeasons:
    result = usualSeason

# --- Folders of the computer ---
# The player chooses one of them.

proc listFolders*(folder: string): seq[string] =
  ## The paths of the folders in one, by name, but for hidden ones. There are none in a folder that
  ## the program may not look into.
  for (path, isFolder) in folder.walkFolder:
    if isFolder and not path.extractFilename.startsWith('.'): result.add path
  result.sort(cmpIgnoreCase)

proc listArchives*(folder: string): seq[string] =
  ## The same for the archives in a folder. In a ZIP file these are only CDs that stay closed there.
  for (path, isFolder) in folder.walkFolder:
    if not isFolder and path.findKind.isSome and not path.extractFilename.startsWith('.'):
      result.add path
  result.sort(cmpIgnoreCase)

proc listDrives*(): seq[string] =
  ## Where the folders of each drive begin that has something in it. Only Windows has more than one
  ## beginning; elsewhere the player gets everywhere from any folder.
  result = @[]
  when defined(windows):
    for letter in 'A' .. 'Z':
      let drive = letter & ":\\"
      if dirExists(drive): result.add drive

proc findFolder*(typed: string): Option[string] =
  ## The full path of a folder, if there is such a one. A `~` at its beginning is the player's own.
  let folder = typed.expandTilde.absolutePath.normalizedPath
  if folder.hasFolder: some(folder) else: none(string)
