## Where the player's copy of the game is, and where the app keeps its own files.

import std/[options, os, sequtils]
import ../io/game_files
import sdl

const
  appName = "champytoo"
  formerName = "championship-manager-9798" ## of the app, and so of its folder
  gameName = "cm9798-official"
  playerFile = "players.db1" ## which every copy of the game has

proc saveFolder*(): string =
  ## The app's own folder, which the system chooses.
  let path = getPrefPath(nil, appName)
  if path == nil: raise newException(OSError, $getError())
  defer: sdlFree(path)
  $path

proc copyOnce*(source, target: string) =
  ## Copy a folder, unless something is in the target already. It gets there as a whole or not at
  ## all, also if the program is stopped meanwhile.
  if not dirExists(source) or toSeq(walkDir(target)).len > 0: return
  let unfinished = target & ".unfinished"
  removeDir(unfinished)
  copyDir(source, unfinished)
  removeDir(target)
  moveDir(unfinished, target)

proc bringFormerGames*() =
  ## Take over the saved games from before the app had its name. The old folder stays as it is.
  let folder = saveFolder().normalizedPath
  copyOnce(folder.parentDir / formerName, folder)

proc namedFolder*(): string = getEnv("CM9798")
  ## The folder with a copy of the game that the player asks for, or "".

proc savedGamesFolder*(): string =
  ## Where games are saved. Those of another copy, such as an invented game, have a place of their
  ## own, so that they cannot replace the usual ones.
  let named = namedFolder().normalizedPath.lastPathPart
  saveFolder() / (if named in ["", gameName]: "port" else: "port-" & named)

proc oldGamesFolder*(): string = saveFolder() / "original"
  ## Where games were kept while the app still ran the original.

proc hasGame(folder: string): bool = openGameFiles(folder).findPath(playerFile).isSome

proc findGame*(): Option[string] =
  ## The folder with the player's copy of the game: in the app's own folder, or while the app is
  ## developed, in this repository. The variable `CM9798` can name another one, and then only that
  ## counts.
  let inRepository = currentSourcePath.parentDir.parentDir.parentDir / gameName
  let named = namedFolder()
  let folders = if named != "": @[named] else: @[saveFolder() / gameName, inRepository]
  for folder in folders:
    if folder.hasGame: return some(folder)
  none(string)
