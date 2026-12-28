## The files that the game comes with, wherever they are and in whatever letters their names are.
## Some have something of the program's own to stand in for them, so that other databases can be
## played without them.

import std/options
import game_files

type ReadOfficial* = proc (name: string): string {.gcsafe.}
  ## Get the contents of a file, such as `players.db1`.

const
  neededFiles* = ["tmdata.db1", "players.db1", "mgdata.db1"]
    ## for a new game: the teams, the players and the managers
  commentaryFile* = "eng_mtch.txt"
  ownCommentary = staticRead("../../assets/match_comments.txt")
  noCareers = "\0\0" ## how many there are

func standIn(name: string): Option[string] =
  ## What a file has that is missing: comments in the program's own words, or no entries.
  case name
  of commentaryFile: some(ownCommentary)
  of "plhist98.bin": some(noCareers)
  of "exnmes.txt", "hiscores.bin": some("")
  else: none(string)

proc openOfficial*(folder: string): ReadOfficial =
  ## The files in a folder.
  let files = openGameFiles(folder)
  result = proc (name: string): string {.gcsafe.} =
    let path = files.findPath(name)
    if path.isSome: return readFile(path.get)
    let ours = name.standIn
    if ours.isNone: raise newException(IOError, "there is no " & name & " in " & folder)
    ours.get
