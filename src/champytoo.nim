## ChampyToo: the window, and the game that is played in it.
##
##     champytoo [--keep-bug=NAME]
##
## The names of bugs are in `sim/bugs.nim`. The option can be there several times.

import std/[options, os, sugar, times]
import app/[folders, game_session, playing, problems, sdl, window, window_display]
import io/game_files
import play/whole_game
import play/menus/game_shelf
import sim/[bugs, random]
import ui/[display, lettering]
import world/game_store

proc open(window: ref GameWindow; kept: Option[WindowSettings]) =
  ## Show the window as the player left it. At first it fills the screen of a handheld.
  window[].open(programName, readGameFonts(), kept.map(it => it.place))
  let fills = if kept.isSome: kept.get.fillsScreen else: window[].isOnSmallScreen
  if fills or not canLeaveScreen(): window[].fillScreen(true)

proc keep(window: ref GameWindow; folder: string) =
  ## Remember how the window is. The game has ended, and does not write to the file any more.
  var settings = readSettings(folder)
  settings.window = some(window[].settings)
  folder.keepSettings(settings)

proc play(window: ref GameWindow; gameFolder, folder: string; keptBugs: set[Bug]): Ending =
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
                                    keptBugs)
    display.tellReports
    game.play)
  window.play(session)

proc main(keptBugs: set[Bug]; gameFolder: string): int =
  let folder = savedGamesFolder()
  result = QuitSuccess
  let window = new GameWindow
  window.open(readSettings(folder).window)
  let ending = window.play(gameFolder, folder, keptBugs)
  if ending.reason == failed: keepReport(ending.message, ending.origin) # before all else
  if canLeaveScreen(): window.keep(folder)
  window[].close
  if ending.reason == failed:
    tellProblem(ending.message, packReports())
    result = QuitFailure

proc run(arguments: seq[string]): int =
  ## Play, and return what the program ends with.
  try:
    renameOldFolder(saveFolder())
    beginReports(reportFolder(), autosavePath())
  except OSError: discard # Without a folder nothing is written, but the player sees what is wrong.
  let (keptBugs, gameFolder) =
    try: (readKeptBugs(arguments), findGame())
    except CatchableError as mistake: # of the player, so there is nothing to report
      tellProblem(mistake.msg)
      return QuitFailure
  try: main(keptBugs, gameFolder)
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
