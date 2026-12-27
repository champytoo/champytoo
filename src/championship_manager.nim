## Championship Manager 97/98: the window, and the original running beside it.
##
##     championship_manager [--verbose] [--no-resume] [--keep-bug=NAME]
##
## `--verbose` prints what the original asks DOS. `--no-resume` starts at the front menu, not where
## the window was closed. The names of bugs are in `host/fixes.nim`.

import std/[monotimes, options, os, sequtils, times]
import app/[controller, folders, player_action, session, settings, window]
import host/[computer, disk, game_fonts, graphics_card, input]

const
  title = "Championship Manager 97/98"
  busyAfter = initDuration(milliseconds = 250) ## without a request, the pointer says "busy"
  mostPatience = initDuration(seconds = 5) ## for keeping the game when the player leaves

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
    of switchPictureAction: app.window[].switchPicture
    of savePictureAction:
      app.window[].savePicture(saveFolder() / now().format("'picture-'yyyyMMdd-HHmmss'.png'"))
    of leaveAction: app.session.leave

proc showNews(app: App) =
  ## Show what the original has drawn since the last time.
  app.window[].paint(app.session.takeDrawings)
  if app.window.showsPixels:
    let picture = new Picture
    var palette: Palette
    app.session.look(picture[], palette)
    app.window[].showPixels(picture[], palette)
  app.window[].showPointer(app.mouse, busy = app.session.silence > busyAfter)
  app.window[].refresh

proc play(app: var App; isVerbose: bool): Ending =
  ## Go on until the original ends, and return why. When the player leaves it gets some time to keep
  ## the game, unless they close the window again.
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
    app.showNews

proc main() =
  let settings = readSettings(commandLineParams())
  let game = findGame()
  if game.isNone:
    raise newException(IOError, "The game's files were not found.\n\n" &
        "Put your copy of Championship Manager 97/98, with the official patch (v2.93), in\n" &
        saveFolder() / "cm9798-official")
  let disk = newDisk(game.get, writtenFolder())
  var app = App(window: new GameWindow, mouse: newInput().mouse)
  app.window[].open(title, disk.readGameFonts)
  app.session = startSession(disk, settings.session)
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
