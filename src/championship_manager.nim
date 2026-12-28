## Championship Manager 97/98: the window, and the game that is played in it.
##
##     championship_manager [--no-glow] [--keep-bug=NAME]
##     championship_manager --original [--verbose] [--no-resume] [--no-glow] [--keep-bug=NAME]
##
## `--no-glow` shows no light around what a controller has selected. The names of bugs are in
## `sim/bugs.nim`. `--original` runs the original in an emulator, with the port's pages and rules,
## as long as that is there. `--verbose` then prints what it asks DOS, and `--no-resume` starts at
## the front menu, not where the window was closed.

import std/[options, os, times]
import app/[folders, playing, port_session, session, settings, window, window_display]
import host/disk
import io/game_files
import mode/game_shelf
import offices/own_game
import sim/random
import ui/[ending, game_fonts]

const title = "Championship Manager 97/98"

proc playOriginal(window: ref GameWindow; gameFolder: string; settings: Settings): Ending =
  ## Play with the original beside the window.
  let session = startSession(newDisk(gameFolder, writtenFolder()), settings.session)
  result = window.play(session, settings.isVerbose, settings.hasGlow)
  if result.reason == exited: session.forgetAutosave # who quits inside the game is done with it

proc playPort(window: ref GameWindow; gameFolder: string; settings: Settings): Ending =
  ## Play the port, which needs nothing of the original but its data.
  let folder = saveFolder() / "port"
  let places = @[Place(name: "Earlier Games In This App", folder: writtenFolder()),
                 Place(name: "Your Copy Of The Game", folder: gameFolder)]
  let luck = Random(state: uint32(getTime().toUnix and 0xFFFF_FFFF))
  let session = startPortSession(openGameFiles(gameFolder), luck, proc (display: WindowDisplay) =
    display.newOwnGame(gameFolder, folder, luck,
                       newAutosave(folder / "autosave"), places, settings.keptBugs).play)
  window.play(session, settings.isVerbose, settings.hasGlow)

proc main() =
  let settings = readSettings(commandLineParams())
  let game = findGame()
  if game.isNone:
    raise newException(IOError, "The game's files were not found.\n\n" &
        "Put your copy of Championship Manager 97/98, with the official patch (v2.93), in\n" &
        saveFolder() / "cm9798-official")
  let window = new GameWindow
  window[].open(title, openGameFiles(game.get).readGameFonts)
  let ending = if settings.usesOriginal: window.playOriginal(game.get, settings)
               else: window.playPort(game.get, settings)
  window[].close
  if ending.reason == failed: raise newException(CatchableError, ending.message)

when isMainModule:
  try: main()
  except CatchableError:
    stderr.writeLine(getCurrentExceptionMsg())
    showProblem(title, getCurrentExceptionMsg())
    quit(QuitFailure)
  quit(QuitSuccess) # at once: the original may be in the middle of a long computation
