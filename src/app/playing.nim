## The window and the game beside it, until one of them ends.

import std/[monotimes, options, os, sequtils, times]
import ../ui/mouse
import controller, folders, game_session, player_action, window

type Playing = object
  window: ref GameWindow
  session: GameSession
  controller: Controller
  mouse: MouseState

const
  busyAfter = initDuration(milliseconds = 250) ## without waiting, the pointer says "busy"
  mostPatience = initDuration(seconds = 5) ## for keeping the game when the player leaves

proc screen(playing: Playing): Screen =
  ## What the controller works with now.
  Screen(controls: playing.session.controls, mouse: playing.mouse, typing: playing.session.typing)

proc act(playing: var Playing; actions: seq[PlayerAction]) =
  ## Do what the player asks. Most of what a controller asks for is done with mouse and keys.
  for action in actions:
    case action.kind
    of mouseAction:
      playing.mouse = action.mouse
      playing.session.sendMouse(action.mouse)
    of keyAction: playing.session.sendKey(action.code)
    of gamepadPressed: playing.act(playing.controller.press(playing.screen, action.button))
    of gamepadReleased: playing.act(playing.controller.release(playing.screen, action.button))
    of stickMoved: playing.controller.moveStick(action.stick)
    of gamepadRemoved: playing.act(playing.controller.letGo(playing.screen))
    of fullscreenAction: playing.window[].toggleFullscreen
    of switchPictureAction: playing.window[].switchPicture
    of savePictureAction:
      playing.window[].savePicture(
        saveFolder() / now().format("'picture-'yyyyMMdd-HHmmss'.png'"))
    of leaveAction: playing.session.leave

proc showNews(playing: Playing) =
  ## Show what the game has drawn since the last time.
  playing.window[].paint(playing.session.takeDrawings)
  playing.window[].showPointer(playing.mouse, busy = playing.session.silence > busyAfter)
  playing.window[].refresh

proc play*(window: ref GameWindow; session: GameSession; isVerbose = false): Ending =
  ## Go on until the game ends, and return why. When the player leaves it gets some time to keep
  ## what was played, unless they close the window again.
  var playing = Playing(window: window, session: session, mouse: restingMouse())
  var leaveBy: Option[MonoTime]
  var lastTime = getMonoTime()
  while true:
    let now = getMonoTime()
    let actions = window[].nextActions
    playing.act(actions)
    playing.act(playing.controller.update(playing.screen,
                                          (now - lastTime).inMicroseconds.float / 1_000_000))
    lastTime = now
    if actions.anyIt(it.kind == leaveAction):
      if leaveBy.isSome: return Ending(reason: left)
      leaveBy = some(now + mostPatience)
    if leaveBy.isSome and now > leaveBy.get: return Ending(reason: left)
    while (let event = session.nextEvent; event.isSome):
      if isVerbose: stderr.writeLine(event.get)
    if session.ending.isSome: return session.ending.get
    playing.showNews
