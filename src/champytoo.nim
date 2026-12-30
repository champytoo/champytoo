## ChampyToo: the window, and the game that is played in it.
##
##     champytoo [--no-glow] [--light-mixing=0.5] [--keep-bug=NAME] [--translation=FILE]
##
## `--no-glow` shows no light around what a controller has selected. `--light-mixing` is from 0
## to 1: with less, edges are sharper but light letters lose some of their light, at window sizes
## between whole steps. The names of bugs are in `sim/bugs.nim`. With `--translation` the game
## speaks the language of a file that somebody is working on, see `tools/texts.nim`.

import std/times
import app/[folders, game_session, playing, problems, sdl, settings, window, window_display]
import io/[game_files, translations]
import play/whole_game
import play/menus/game_shelf
import sim/random
import ui/[display, languages, lettering]

proc play(window: ref GameWindow; gameFolder: string; settings: Settings): Ending =
  ## Play, with what the player has brought and with the copy of the original in a folder, if any.
  let (folder, autosave) = (savedGamesFolder(), autosavePath())
  let places = if gameFolder == "": @[] else: @[gameFolder]
  let luck = Random(state: uint32(getTime().toUnix and 0xFFFF_FFFF))
  let (canShowCrt, isSoftScreen) = (window[].canShowCrt, window[].isOnSoftScreen)
  let session = startSession(openGameFiles(gameFolder), luck, proc (display: WindowDisplay) =
    display.canShowCrt = canShowCrt
    display.isSoftScreen = isSoftScreen
    let game = display.newWholeGame(gameFolder, folder, luck, newAutosave(autosave), places,
                                    settings.keptBugs)
    display.tellReports
    game.play)
  window.play(session, settings.hasGlow)

proc prepare(arguments: seq[string]): tuple[settings: Settings; gameFolder: string] =
  ## Do what the player asks for on the command line.
  result = (readSettings(arguments), findGame())
  let file = result.settings.translationFile
  if file != "": speak(readFile(file).readTranslations)

proc main(settings: Settings; gameFolder: string): int =
  result = QuitSuccess
  let window = new GameWindow
  window[].open(programName, readGameFonts(), settings.lightMixing)
  if window[].isOnSmallScreen: window[].fillScreen
  let ending = window.play(gameFolder, settings)
  if ending.reason == failed: keepReport(ending.message, ending.origin) # before all else
  window[].close
  if ending.reason == failed:
    tellProblem(ending.message, packReports())
    result = QuitFailure

proc run(arguments: seq[string]): int =
  ## Play, and return what the program ends with.
  try: beginReports(reportFolder(), autosavePath())
  except OSError: discard # Without a folder nothing is written, but the player sees what is wrong.
  let (settings, gameFolder) =
    try: prepare(arguments)
    except CatchableError as mistake: # of the player, so there is nothing to report
      tellProblem(mistake.msg)
      return QuitFailure
  try: main(settings, gameFolder)
  except Exception as problem:
    keepReport(problem.msg, problem.findOrigin)
    tellProblem(problem.msg, packReports())
    QuitFailure

when defined(android):
  # There the program is a library. SDL calls this beside its own window, and then ends the program.
  proc beginModules() {.importc: "NimMain", cdecl.}

  proc begin(count: cint; words: cstringArray): cint {.exportc: "SDL_main", dynlib, cdecl.} =
    beginModules()
    cint(run(@[]))
elif isMainModule:
  from std/os import commandLineParams
  quit(run(commandLineParams())) # at once: the game may be in the middle of a long computation
