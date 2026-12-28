## The files that the game comes with, wherever they are and in whatever letters their names are.
## Some have something of the program's own to stand in for them, so that other databases can be
## played without them.

import std/[options, sequtils]
import databases, game_files, older_databases

type ReadOfficial* = proc (name: string): string {.gcsafe.}
  ## Get the contents of a file, such as `players.db1`.

const
  (teamFile*, playerFile*, managerFile*) = ("tmdata.db1", "players.db1", "mgdata.db1")
  commentaryFile* = "eng_mtch.txt"
  ownCommentary = staticRead("../../assets/match_comments.txt")
  careerFile* = "plhist98.bin"
  olderCareerFile* = "plhist.bin" ## in the version for 1996/97
  noCareers = "\0\0" ## how many there are

func standIn(name: string): Option[string] =
  ## What a file has that is missing: comments in the program's own words, or no entries.
  case name
  of commentaryFile: some(ownCommentary)
  of careerFile, olderCareerFile: some(noCareers)
  of "exnmes.txt", "hiscores.bin": some("")
  else: none(string)

func hasOlderPlayers(files: GameFiles): bool =
  ## Are the players in the two files of the version for 1996/97?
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
