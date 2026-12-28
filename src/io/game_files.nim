## The folder with the player's copy of the game. It is only ever read.

import std/[options, os, strutils, tables]

type GameFiles* = object
  paths: Table[string, string] ## the path of each file by its name in lower case

proc openGameFiles*(path: string): GameFiles =
  result = GameFiles()
  for kind, file in walkDir(path):
    if kind in {pcFile, pcLinkToFile}:
      result.paths[file.extractFilename.toLowerAscii] = file

func findPath*(files: GameFiles; name: string): Option[string] =
  ## Where the file with this name is, in small or large letters.
  let name = name.toLowerAscii
  if name in files.paths: some(files.paths[name]) else: none(string)
