## Championship Manager 97/98: the window, and the original running beside it.
##
##     championship_manager [--verbose] [--no-resume] [--keep-bug=NAME]
##
## `--verbose` prints what the original asks DOS. `--no-resume` starts at the front menu, not where
## the window was closed. The names of bugs are in `host/fixes.nim`.

import std/[monotimes, options, os, strutils, times]
import app/[folders, session, window]
import host/[computer, disk, fixes, graphics_card, original]

const
  title = "Championship Manager 97/98"
  busyAfter = initDuration(milliseconds = 250) ## without a request, the pointer says "busy"
  mostPatience = initDuration(seconds = 5) ## for keeping the game when the player leaves

type Settings = object
  isVerbose: bool
  session: SessionOptions

proc readSettings(arguments: seq[string]): Settings =
  ## What the command line asks for.
  result.session.autosavePath = saveFolder() / "autosave"
  for argument in arguments:
    if argument == "--verbose": result.isVerbose = true
    elif argument == "--no-resume": result.session.resume = false
    elif argument.startsWith("--keep-bug="):
      result.session.original.keptBugs.incl parseEnum[Bug](argument.split('=')[1])
    else: raise newException(ValueError, "unknown option: " & argument)

proc act(window: var GameWindow; session: Session; action: PlayerAction) =
  ## Do what the player asks.
  case action.kind
  of mouseAction: session.sendMouse(action.mouse)
  of keyAction: session.sendKey(action.code)
  of fullscreenAction: window.toggleFullscreen
  of savePictureAction:
    window.savePicture(saveFolder() / now().format("'picture-'yyyyMMdd-HHmmss'.png'"))
  of leaveAction: session.leave

proc play(window: var GameWindow; session: Session; isVerbose: bool): Ending =
  ## Go on until the original ends, and return why. When the player leaves it gets some time to keep
  ## the game, unless they close the window again.
  let picture = new Picture
  var palette: Palette
  var leaveBy: Option[MonoTime]
  while true:
    for action in window.nextActions:
      window.act(session, action)
      if action.kind == leaveAction:
        if leaveBy.isSome: return Ending(reason: left)
        leaveBy = some(getMonoTime() + mostPatience)
    if leaveBy.isSome and getMonoTime() > leaveBy.get: return Ending(reason: left)
    while (let event = session.nextEvent; event.isSome):
      if isVerbose: stderr.writeLine(event.get)
    if session.ending.isSome: return session.ending.get
    window.showBusy(session.silence > busyAfter)
    session.look(picture[], palette)
    window.show(picture[], palette)

proc main() =
  let settings = readSettings(commandLineParams())
  let game = findGame()
  if game.isNone:
    raise newException(IOError, "The game's files were not found.\n\n" &
        "Put your copy of Championship Manager 97/98, with the official patch (v2.93), in\n" &
        saveFolder() / "cm9798-official")
  let window = new GameWindow
  window[].open(title)
  let session = startSession(newDisk(game.get, writtenFolder()), settings.session)
  let ending = window[].play(session, settings.isVerbose)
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
