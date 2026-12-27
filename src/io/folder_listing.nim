## The folders of the player's computer, to choose one of them. They are only ever looked at.

import std/[algorithm, os, strutils]

proc listFolders*(folder: string): seq[string] =
  ## The paths of the folders in one, by name, but for hidden ones. There are none in a folder that
  ## the player must not read.
  for kind, path in walkDir(folder):
    if kind in {pcDir, pcLinkToDir} and not path.extractFilename.startsWith('.'): result.add path
  result.sort(cmpIgnoreCase)
