## The folder with the player's copy of the game. It is only ever read.

import std/[options, os, strutils, tables]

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
