## Championship Manager 97/98: the window, and the game that is played in it.
##
##     championship_manager [--no-glow] [--light-mixing=0.5] [--keep-bug=NAME]
##
## `--no-glow` shows no light around what a controller has selected. `--light-mixing` is from 0
## to 1: with less, edges are sharper but light letters lose some of their light, at window sizes
## between whole steps. The names of bugs are in `sim/bugs.nim`.

import std/[options, os, times]
import app/[folders, game_session, playing, settings, window, window_display]
import io/game_files
import mode/game_shelf
import offices/own_game
import sim/random
import ui/[ending, game_fonts]

const title = "Championship Manager 97/98"

proc play(window: ref GameWindow; gameFolder: string; settings: Settings): Ending =
  ## Play the game that the files in a folder belong to.
  let folder = savedGamesFolder()
  var places = @[Place(name: "Your Copy Of The Game", folder: gameFolder)]
  if dirExists(oldGamesFolder()):
    places.insert Place(name: "Earlier Games In This App", folder: oldGamesFolder())
  let luck = Random(state: uint32(getTime().toUnix and 0xFFFF_FFFF))
  let session = startSession(openGameFiles(gameFolder), luck, proc (display: WindowDisplay) =
    display.newOwnGame(gameFolder, folder, luck,
                       newAutosave(folder / "autosave"), places, settings.keptBugs).play)
  window.play(session, settings.hasGlow)

proc howToAddGame(): string =
  if namedFolder() != "":
    "There is no copy of the game in " & namedFolder() & ", which CM9798 names."
  else:
    "The game's files were not found.\n\nPut your copy of Championship Manager 97/98, with the " &
      "official patch (v2.93), in\n" & saveFolder() / "cm9798-official"

proc main() =
  let settings = readSettings(commandLineParams())
  let game = findGame()
  if game.isNone: raise newException(IOError, howToAddGame())
  let window = new GameWindow
  window[].open(title, openGameFiles(game.get).readGameFonts, settings.lightMixing)
  let ending = window.play(game.get, settings)
  window[].close
  if ending.reason == failed: raise newException(CatchableError, ending.message)

when isMainModule:
  try: main()
  except CatchableError:
    stderr.writeLine(getCurrentExceptionMsg())
    showProblem(title, getCurrentExceptionMsg())
    quit(QuitFailure)
  quit(QuitSuccess) # at once: the game may be in the middle of a long computation
