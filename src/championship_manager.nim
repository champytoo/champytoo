## Championship Manager 97/98: the window, and the original running beside it.
##
##     championship_manager [--verbose] [--no-resume] [--keep-bug=NAME]
##
## `--verbose` prints what the original asks DOS. `--no-resume` starts at the front menu, not where
## the window was closed. The names of bugs are in `host/fixes.nim`.

import std/[monotimes, options, os, sequtils, strutils, times]
import app/[controller, folders, player_action, session, window]
import host/[computer, disk, fixes, graphics_card, input, original]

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

type App = object
  window: ref GameWindow
  session: Session
  controller: Controller
  mouse: MouseState

proc screen(app: App): Screen =
  ## What the controller works with now.
  Screen(controls: app.session.controls, mouse: app.mouse, typing: app.session.typing)

proc act(app: var App; actions: seq[PlayerAction]) =
  ## Do what the player asks. Most of what a controller asks for is done with mouse and keys.
  for action in actions:
    case action.kind
    of mouseAction:
      app.mouse = action.mouse
      app.session.sendMouse(action.mouse)
    of keyAction: app.session.sendKey(action.code)
    of gamepadPressed: app.act(app.controller.press(app.screen, action.button))
    of gamepadReleased: app.act(app.controller.release(app.screen, action.button))
    of stickMoved: app.controller.moveStick(action.stick)
    of gamepadRemoved: app.act(app.controller.letGo(app.screen))
    of fullscreenAction: app.window[].toggleFullscreen
    of savePictureAction:
      app.window[].savePicture(saveFolder() / now().format("'picture-'yyyyMMdd-HHmmss'.png'"))
    of leaveAction: app.session.leave

proc play(app: var App; isVerbose: bool): Ending =
  ## Go on until the original ends, and return why. When the player leaves it gets some time to keep
  ## the game, unless they close the window again.
  let picture = new Picture
  var palette: Palette
  var leaveBy: Option[MonoTime]
  var lastTime = getMonoTime()
  while true:
    let now = getMonoTime()
    let actions = app.window[].nextActions
    app.act(actions)
    app.act(app.controller.update(app.screen, (now - lastTime).inMicroseconds.float / 1_000_000))
    lastTime = now
    if actions.anyIt(it.kind == leaveAction):
      if leaveBy.isSome: return Ending(reason: left)
      leaveBy = some(now + mostPatience)
    if leaveBy.isSome and now > leaveBy.get: return Ending(reason: left)
    while (let event = app.session.nextEvent; event.isSome):
      if isVerbose: stderr.writeLine(event.get)
    if app.session.ending.isSome: return app.session.ending.get
    app.window[].showBusy(app.session.silence > busyAfter)
    app.session.look(picture[], palette)
    app.window[].show(picture[], palette)

proc main() =
  let settings = readSettings(commandLineParams())
  let game = findGame()
  if game.isNone:
    raise newException(IOError, "The game's files were not found.\n\n" &
        "Put your copy of Championship Manager 97/98, with the official patch (v2.93), in\n" &
        saveFolder() / "cm9798-official")
  var app = App(window: new GameWindow)
  app.window[].open(title)
  app.session = startSession(newDisk(game.get, writtenFolder()), settings.session)
  let ending = app.play(settings.isVerbose)
  app.window[].close
  case ending.reason
  of failed: raise newException(CatchableError, ending.message)
  of exited: app.session.forgetAutosave # who quits inside the game is done with it
  of returned, left: discard

when isMainModule:
  try: main()
  except CatchableError:
    stderr.writeLine(getCurrentExceptionMsg())
    showProblem(title, getCurrentExceptionMsg())
    quit(QuitFailure)
  quit(QuitSuccess) # at once: the original may be in the middle of a long computation
