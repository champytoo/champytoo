## Championship Manager 97/98: the window, and the original running beside it.
##
##     championship_manager [--verbose] [--no-resume] [--no-glow] [--keep-bug=NAME]
##
## `--verbose` prints what the original asks DOS. `--no-resume` starts at the front menu, not where
## the window was closed. `--no-glow` shows no light around what a controller has selected. The
## names of bugs are in `host/fixes.nim`.

import std/[options, os]
import app/[folders, playing, session, settings, window]
import host/disk
import ui/game_fonts

const title = "Championship Manager 97/98"

proc main() =
  let settings = readSettings(commandLineParams())
  let game = findGame()
  if game.isNone:
    raise newException(IOError, "The game's files were not found.\n\n" &
        "Put your copy of Championship Manager 97/98, with the official patch (v2.93), in\n" &
        saveFolder() / "cm9798-official")
  let disk = newDisk(game.get, writtenFolder())
  let window = new GameWindow
  window[].open(title, disk.game.readGameFonts)
  let session = startSession(disk, settings.session)
  let ending = window.play(session, settings.isVerbose, settings.hasGlow)
  window[].close
  case ending.reason
  of failed: raise newException(CatchableError, ending.message)
  of exited: session.forgetAutosave # who quits inside the game is done with it
  of returned, left: discard

when isMainModule:
  try: main()
  except CatchableError:
    stderr.writeLine(getCurrentExceptionMsg())
    showProblem(title, getCurrentExceptionMsg())
    quit(QuitFailure)
  quit(QuitSuccess) # at once: the original may be in the middle of a long computation
