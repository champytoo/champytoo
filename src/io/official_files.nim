## The files that the game comes with, wherever they are and in whatever letters their names are.

import std/[os, strutils, tables]

type ReadOfficial* = proc (name: string): string {.gcsafe.}
  ## Get the contents of a file, such as `players.db1`.

proc openOfficial*(folder: string): ReadOfficial =
  ## The files in a folder.
  var paths: Table[string, string]
  for path in walkFiles(folder / "*"): paths[path.extractFilename.toLowerAscii] = path
  result = proc (name: string): string {.gcsafe.} =
    if name notin paths: raise newException(IOError, "there is no " & name & " in " & folder)
    readFile(paths[name])
