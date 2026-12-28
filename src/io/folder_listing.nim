## The folders of the player's computer, to choose one of them. They are only ever looked at.

import std/[algorithm, options, os, strutils]

proc listFolders*(folder: string): seq[string] =
  ## The paths of the folders in one, by name, but for hidden ones. There are none in a folder that
  ## the player must not read.
  for kind, path in walkDir(folder):
    if kind in {pcDir, pcLinkToDir} and not path.extractFilename.startsWith('.'): result.add path
  result.sort(cmpIgnoreCase)

proc findFolder*(typed: string): Option[string] =
  ## The full path of a folder, if there is such a one. A `~` at its beginning is the player's own.
  let folder = typed.expandTilde.absolutePath.normalizedPath
  if dirExists(folder): some(folder) else: none(string)
