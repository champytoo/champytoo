## Where the player's copy of the game is, and where the app keeps its own files.

import std/os
import ../io/[game_files, official_files]
import sdl

const
  appName = "champytoo"
  gameName = "cm9798-official"
  rememberedName = "game-folder" ## of the file that says where the player has their copy
  inRepository =
    when defined(packaged): "" # for players, who shall not see where the program was made
    else: currentSourcePath.parentDir.parentDir.parentDir / gameName

proc saveFolder*(): string =
  ## The app's own folder, which the system chooses.
  let path = getPrefPath(nil, appName)
  if path == nil: raise newException(OSError, $getError())
  defer: sdlFree(path)
  $path

proc namedFolder*(): string = getEnv("CM9798")
  ## The folder with a copy of the game that the player asks for, or "".

proc savedGamesFolder*(): string =
  ## Where games are saved. Those of another copy, such as an invented game, have a place of their
  ## own, so that they cannot replace the usual ones.
  let named = namedFolder().normalizedPath.lastPathPart
  saveFolder() / (if named in ["", gameName]: "port" else: "port-" & named)

proc hasGame(folder: string): bool = playerFile notin openGameFiles(folder).missingFiles
  ## Every copy of the game has the players.

proc remember*(folder: string; ownFolder = saveFolder()) =
  ## Look for the game in this folder first from the next start on, unless `CM9798` names one.
  if namedFolder() != "": return
  try: writeFile(ownFolder / rememberedName, folder)
  except IOError: discard # then the player has to choose it again

proc remembered(ownFolder: string): string =
  ## The folder that was chosen last, or "".
  try: readFile(ownFolder / rememberedName)
  except IOError: ""

proc findGame*(ownFolder = saveFolder()): string =
  ## The folder for the player's copy of the game: the one that they have chosen in the game, one in
  ## the app's own folder, or while the app is developed, in this repository. If there is no copy in
  ## any of them, it is where the player can put one. The variable `CM9798` can name another folder,
  ## and then the game has to be in that.
  let named = namedFolder()
  if named != "":
    if named.hasGame: return named
    raise newException(IOError, "There is no copy of the game in " & named &
      ", which CM9798 names.")
  let usual = ownFolder / gameName
  for folder in [ownFolder.remembered, usual, inRepository]:
    if folder != "" and folder.hasGame: return folder
  usual
