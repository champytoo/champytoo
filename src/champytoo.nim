## ChampyToo: the window, and the game that is played in it.
##
##     champytoo [--no-glow] [--light-mixing=0.5] [--keep-bug=NAME] [--translation=FILE]
##
## `--no-glow` shows no light around what a controller has selected. `--light-mixing` is from 0
## to 1: with less, edges are sharper but light letters lose some of their light, at window sizes
## between whole steps. The names of bugs are in `sim/bugs.nim`. With `--translation` the game
## speaks the language of a file that somebody is working on, see `tools/texts.nim`.

import std/[os, times]
import app/[folders, game_session, playing, problems, sdl, settings, window, window_display]
import io/[game_files, translations]
import play/whole_game
import play/menus/game_shelf
import sim/random
import ui/[display, languages, lettering]

proc play(window: ref GameWindow; gameFolder: string; settings: Settings): Ending =
  ## Play, with what the player has brought and with the copy of the original in a folder, if any.
  let folder = savedGamesFolder()
  let places = if gameFolder == "": @[] else: @[gameFolder]
  let luck = Random(state: uint32(getTime().toUnix and 0xFFFF_FFFF))
  let (canShowCrt, isSoftScreen) = (window[].canShowCrt, window[].isOnSoftScreen)
  let session = startSession(openGameFiles(gameFolder), luck, proc (display: WindowDisplay) =
    display.canShowCrt = canShowCrt
    display.isSoftScreen = isSoftScreen
    display.newWholeGame(gameFolder, folder, luck,
                         newAutosave(folder / "autosave"), places, settings.keptBugs).play)
  window.play(session, settings.hasGlow)

proc main(arguments: seq[string]): int =
  let settings = readSettings(arguments)
  if settings.translationFile != "": speak(readFile(settings.translationFile).readTranslations)
  let gameFolder = findGame()
  result = QuitSuccess
  let window = new GameWindow
  window[].open(programName, readGameFonts(), settings.lightMixing)
  if window[].isOnSmallScreen: window[].fillScreen
  let ending = window.play(gameFolder, settings)
  window[].close
  if ending.reason == failed:
    report(ending.message, ending.origin)
    result = QuitFailure

proc run(arguments: seq[string]): int =
  ## Play, and return what the program ends with.
  try: main(arguments)
  except Exception as problem:
    report(problem.msg, problem.findOrigin)
    QuitFailure

when defined(android):
  # There the program is a library. SDL calls this beside its own window, and then ends the program.
  proc beginModules() {.importc: "NimMain", cdecl.}

  proc begin(count: cint; words: cstringArray): cint {.exportc: "SDL_main", dynlib, cdecl.} =
    beginModules()
    cint(run(@[]))
elif isMainModule:
  quit(run(commandLineParams())) # at once: the game may be in the middle of a long computation
