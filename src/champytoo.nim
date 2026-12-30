## ChampyToo: the window, and the game that is played in it.
##
##     champytoo [--no-glow] [--light-mixing=0.5] [--keep-bug=NAME] [--translation=FILE]
##
## `--no-glow` shows no light around what a controller has selected. `--light-mixing` is from 0
## to 1: with less, edges are sharper but light letters lose some of their light, at window sizes
## between whole steps. The names of bugs are in `sim/bugs.nim`. With `--translation` the game
## speaks the language of a file that somebody is working on, see `tools/texts.nim`.

import std/[options, os, sugar, times]
import app/[arguments, folders, game_session, playing, problems, sdl, window, window_display]
import io/[game_files, translations]
import play/whole_game
import play/menus/game_shelf
import sim/random
import ui/[display, languages, lettering]
import world/game_store

proc open(window: ref GameWindow; kept: Option[WindowSettings]; lightMixing: float) =
  ## Show the window as the player left it. At first it fills the screen of a handheld.
  window[].open(programName, readGameFonts(), lightMixing, kept.map(it => it.place))
  let fills = if kept.isSome: kept.get.fillsScreen else: window[].isOnSmallScreen
  if fills or not canLeaveScreen(): window[].fillScreen(true)

proc keep(window: ref GameWindow; folder: string) =
  ## Remember how the window is. The game has ended, and does not write to the file any more.
  var settings = readSettings(folder)
  settings.window = some(window[].settings)
  folder.keepSettings(settings)

proc play(window: ref GameWindow; gameFolder, folder: string; arguments: Arguments): Ending =
  ## Play, with what the player has brought and with the copy of the original in a folder, if any.
  let places = if gameFolder == "": @[] else: @[gameFolder]
  let luck = Random(state: uint32(getTime().toUnix and 0xFFFF_FFFF))
  let (canShowCrt, isSoftScreen) = (window[].canShowCrt, window[].isOnSoftScreen)
  let session = startSession(openGameFiles(gameFolder), luck, proc (display: WindowDisplay) =
    display.canShowCrt = canShowCrt
    display.isSoftScreen = isSoftScreen
    display.canLeaveScreen = canLeaveScreen()
    display.pictureFolder = saveFolder().normalizedPath
    let game = display.newWholeGame(gameFolder, folder, luck, newAutosave(autosavePath()), places,
                                    arguments.keptBugs)
    display.tellReports
    game.play)
  window.play(session, arguments.hasGlow)

proc prepare(words: seq[string]): tuple[arguments: Arguments; gameFolder: string] =
  ## Do what the player asks for on the command line.
  result = (readArguments(words), findGame())
  let file = result.arguments.translationFile
  if file != "": speak(readFile(file).readTranslations)

proc main(arguments: Arguments; gameFolder: string): int =
  let folder = savedGamesFolder()
  result = QuitSuccess
  let window = new GameWindow
  window.open(readSettings(folder).window, arguments.lightMixing)
  let ending = window.play(gameFolder, folder, arguments)
  if ending.reason == failed: keepReport(ending.message, ending.origin) # before all else
  if canLeaveScreen(): window.keep(folder)
  window[].close
  if ending.reason == failed:
    tellProblem(ending.message, packReports())
    result = QuitFailure

proc run(arguments: seq[string]): int =
  ## Play, and return what the program ends with.
  try: beginReports(reportFolder(), autosavePath())
  except OSError: discard # Without a folder nothing is written, but the player sees what is wrong.
  let (wishes, gameFolder) =
    try: prepare(arguments)
    except CatchableError as mistake: # of the player, so there is nothing to report
      tellProblem(mistake.msg)
      return QuitFailure
  try: main(wishes, gameFolder)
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
  quit(run(commandLineParams())) # at once: the game may be in the middle of a long computation
