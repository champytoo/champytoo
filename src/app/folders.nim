## Where the player's copy of the game is, and where the app keeps its own files.

import std/[options, os]
import sdl

const
  appName = "championship-manager-9798"
  gameName = "cm9798-official"
  programFile = "CM2E16.EXE"

proc saveFolder*(): string =
  ## The app's own folder, which the system chooses.
  let path = getPrefPath(nil, appName)
  if path == nil: raise newException(OSError, $getError())
  defer: sdlFree(path)
  $path

proc oldGamesFolder*(): string = saveFolder() / "original"
  ## Where games were kept while the app still ran the original.

proc findGame*(): Option[string] =
  ## The folder with the player's copy of the game: in the app's own folder, or while the app is
  ## developed, in this repository. The variable `CM9798` names another one.
  let inRepository = currentSourcePath.parentDir.parentDir.parentDir / gameName
  for folder in [getEnv("CM9798"), saveFolder() / gameName, inRepository]:
    if folder.len > 0 and fileExists(folder / programFile): return some(folder)
  none(string)
