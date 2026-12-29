## The files of the player's copy of the game, and the folders of the computer. Only ever read.

import std/[algorithm, options, os, sequtils, strutils, tables]
import databases

# --- Game files ---
# The folder with the player's copy of the game. It is only ever read.

type GameFiles* = object
  paths: Table[string, string] ## the path of each file by its name in lower case

const otherFolderFile* = "other-files.txt"
  ## It names a second folder, for what the first one does not have. A database that the player has
  ## edited has one, as the photos stay where they are.

proc addFiles(files: var GameFiles; folder: string) =
  for kind, file in walkDir(folder):
    let name = file.extractFilename.toLowerAscii
    if kind in {pcFile, pcLinkToFile} and name notin files.paths: files.paths[name] = file

proc openGameFiles*(path: string): GameFiles =
  result = GameFiles()
  result.addFiles(path)
  let other = result.paths.getOrDefault(otherFolderFile)
  if other != "": result.addFiles(readFile(other).strip)

func findPath*(files: GameFiles; name: string): Option[string] =
  ## Where the file with this name is, in small or large letters.
  let name = name.toLowerAscii
  if name in files.paths: some(files.paths[name]) else: none(string)

# --- Official files ---
# The files that the game comes with, wherever they are and in whatever letters their names are.
# Some have something of the program's own to stand in for them, so that other databases can be
# played without them.

type ReadOfficial* = proc (name: string): string {.gcsafe.}
  ## Get the contents of a file, such as `players.db1`.

const
  (teamFile*, playerFile*, managerFile*) = ("tmdata.db1", "players.db1", "mgdata.db1")
  commentaryFile* = "eng_mtch.txt"
  ownCommentary* = staticRead("../../assets/match_comments.txt")
  careerFile* = "plhist98.bin"
  olderCareerFile* = "plhist.bin" ## in the versions before
  noCareers = "\0\0" ## how many there are

func standIn(name: string): Option[string] =
  ## What a file has that is missing: comments in the program's own words, or no entries.
  case name
  of commentaryFile: some(ownCommentary)
  of careerFile, olderCareerFile: some(noCareers)
  of "exnmes.txt", "hiscores.bin": some("")
  else: none(string)

func hasOlderPlayers(files: GameFiles): bool =
  ## Are the players in the two files that the versions before had?
  files.findPath(playerFile).isNone and
    olderPlayerFiles.allIt(files.findPath(it).isSome)

func missingFiles*(files: GameFiles): seq[string] =
  ## What a folder lacks for a new game: the teams, the players or the managers.
  result = @[teamFile, playerFile, managerFile].filterIt(files.findPath(it).isNone)
  if files.hasOlderPlayers: result.keepItIf(it != playerFile)

proc openOfficial*(folder: string): ReadOfficial =
  ## The files in a folder.
  let files = openGameFiles(folder)
  func pathOf(name: string): string = files.findPath(name).get
  result = proc (name: string): string {.gcsafe.} =
    let path = files.findPath(name)
    if path.isSome: return readFile(path.get)
    if name == playerFile and files.hasOlderPlayers:
      return joinDatabases(readFile(pathOf(olderPlayerFiles[0])),
                           readFile(pathOf(olderPlayerFiles[1])))
    let ours = name.standIn
    if ours.isNone: raise newException(IOError, "there is no " & name & " in " & folder)
    ours.get

# --- Folder listing ---
# The folders of the player's computer, to choose one of them. They are only ever looked at.

proc listFolders*(folder: string): seq[string] =
  ## The paths of the folders in one, by name, but for hidden ones. There are none in a folder that
  ## the player must not read.
  for kind, path in walkDir(folder):
    if kind in {pcDir, pcLinkToDir} and not path.extractFilename.startsWith('.'): result.add path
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
  if dirExists(folder): some(folder) else: none(string)
