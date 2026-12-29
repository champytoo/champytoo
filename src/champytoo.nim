## ChampyToo: the window, and the game that is played in it.
##
##     champytoo [--no-glow] [--light-mixing=0.5] [--keep-bug=NAME] [--translation=FILE]
##
## `--no-glow` shows no light around what a controller has selected. `--light-mixing` is from 0
## to 1: with less, edges are sharper but light letters lose some of their light, at window sizes
## between whole steps. The names of bugs are in `sim/bugs.nim`. With `--translation` the game
## speaks the language of a file that somebody is working on, see `tools/texts.nim`.

import std/[os, times]
import app/[about, folders, game_session, playing, problems, settings, window, window_display]
import io/[game_files, translations]
import play/whole_game
import play/menus/game_shelf
import sim/random
import ui/[ending, game_fonts, languages]

proc play(window: ref GameWindow; gameFolder: string; settings: Settings): Ending =
  ## Play the game that the files in a folder belong to.
  let folder = savedGamesFolder()
  let places = @[placeOfOwnCopy(gameFolder)]
  let luck = Random(state: uint32(getTime().toUnix and 0xFFFF_FFFF))
  let session = startSession(openGameFiles(gameFolder), luck, proc (display: WindowDisplay) =
    display.newWholeGame(gameFolder, folder, luck,
                         newAutosave(folder / "autosave"), places, settings.keptBugs,
                         proc (folder: string) = remember(folder)).play)
  window.play(session, settings.hasGlow)

proc main() =
  let settings = readSettings(commandLineParams())
  if settings.translationFile != "": speak(readFile(settings.translationFile).readTranslations)
  let gameFolder = findGame()
  let window = new GameWindow
  window[].open(programName, readGameFonts(), settings.lightMixing)
  let ending = window.play(gameFolder, settings)
  window[].close
  if ending.reason == failed:
    report(ending.message, ending.origin)
    quit(QuitFailure)

when isMainModule:
  try: main()
  except CatchableError as problem:
    report(problem.msg, problem.findOrigin)
    quit(QuitFailure)
  quit(QuitSuccess) # at once: the game may be in the middle of a long computation
