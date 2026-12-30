## Where the app keeps its own files, and a copy of the original for whoever works on the app.

import std/os
import ../io/game_files
import sdl

const
  appName = "champytoo"
  gameName = "cm9798"
  usualFolder = "profile" ## with the saved games, the settings and what the player has imported
  oldFolder = "port" ## as it was called before the first release
  inRepository =
    when defined(packaged): "" # for players, who shall not see where the program was made
    else: currentSourcePath.parentDir.parentDir.parentDir / gameName

proc saveFolder*(): string =
  ## The app's own folder, which the system chooses.
  let path = getPrefPath(nil, appName)
  if path == nil: raise newException(OSError, $getError())
  defer: sdlFree(path)
  $path

proc namedFolder(): string = getEnv("CM9798")
  ## The folder with a copy of the game that the player asks for, or "".

proc savedGamesFolder*(): string =
  ## Where games are saved. Those of another copy, such as an invented game, have a place of their
  ## own, so that they cannot replace the usual ones.
  let named = namedFolder().normalizedPath.lastPathPart
  saveFolder() / (if named in ["", gameName]: usualFolder else: usualFolder & "-" & named)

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

proc hasGame(folder: string): bool = playerFile notin openGameFiles(folder).missingFiles
  ## Every copy of the game has the players.

proc findGame*(): string =
  ## The folder with a copy of the original that is used beside what the player has brought: the one
  ## that the variable `CM9798` names, where the game has to be then, or while the app is developed,
  ## the one in this repository. It is "" for all others.
  let named = namedFolder()
  if named != "":
    if named.hasGame: return named
    raise newException(IOError, "There is no copy of the game in " & named &
      ", which CM9798 names.")
  if inRepository != "" and inRepository.hasGame: inRepository else: ""
