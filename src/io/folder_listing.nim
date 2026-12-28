## The folders of the player's computer, to choose one of them. They are only ever looked at.

import std/[algorithm, options, os, strutils]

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
