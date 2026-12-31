## Where the app keeps its own files.

import std/os
import sdl

const
  appName* = "champytoo"
  usualFolder = "profile" ## with the saved games, the settings and what the player has imported
  oldFolder = "port" ## as it was called before the first release

proc saveFolder*(): string =
  ## The app's own folder, which the system chooses.
  let path = getPrefPath(nil, appName)
  if path == nil: raise newException(OSError, $getError())
  defer: sdlFree(path)
  $path

proc savedGamesFolder*(): string = saveFolder() / usualFolder

proc renameOldFolder*(parent: string) =
  ## Let somebody who has played before the first release keep everything.
  let (old, new) = (parent / oldFolder, parent / usualFolder)
  if old.dirExists and not new.dirExists: moveDir(old, new)

proc autosavePath*(): string = savedGamesFolder() / "autosave"

proc reportFolder*(): string =
  ## Where the reports of problems go. On Android a player cannot reach the app's own folder, so
  ## they go where a computer that is connected can see them.
  when defined(android):
    let shared = getAndroidExternalStoragePath()
    if shared != nil: return $shared
  saveFolder()

proc screenshotFolder*(): string =
  ## Where the player finds pictures easily, if the system has a folder for them.
  let pictures = getUserFolder(FOLDER_PICTURES)
  if pictures != nil: $pictures else: reportFolder()
