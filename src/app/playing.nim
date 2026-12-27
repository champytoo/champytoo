## The window and the game beside it, until one of them ends.

import std/[monotimes, options, os, sequtils, times]
import ../ui/[areas, mouse]
import controller, folders, game_session, navigation, player_action, window

type Playing = object
  window: ref GameWindow
  session: GameSession
  controller: Controller
  mouse: MouseState
  hasGlow: bool ## around what the controller has selected
  usesController: bool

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

func selected(playing: Playing; isBusy: bool): Option[Area] =
  ## What is to glow, if anything: only who plays with the controller needs it.
  let screen = playing.screen
  if not (playing.hasGlow and playing.usesController) or isBusy or screen.typing.isTyping: return
  let control = screen.controls.findAt(screen.mouse.x, screen.mouse.y)
  if control.isSome:
    result = some(area(control.get.x, control.get.y, control.get.width, control.get.height))

proc showNews(playing: Playing) =
  ## Show what the game has drawn since the last time.
  playing.window[].paint(playing.session.takeDrawings)
  let isBusy = playing.session.silence > busyAfter
  playing.window[].select(playing.selected(isBusy))
  playing.window[].showPointer(playing.mouse, isBusy)
  playing.window[].refresh

proc play*(window: ref GameWindow; session: GameSession; isVerbose = false;
           hasGlow = true): Ending =
  ## Go on until the game ends, and return why. When the player leaves it gets some time to keep
  ## what was played, unless they close the window again.
  var playing = Playing(window: window, session: session, mouse: restingMouse(), hasGlow: hasGlow)
  var leaveBy: Option[MonoTime]
  var lastTime = getMonoTime()
  while true:
    let now = getMonoTime()
    let actions = window[].nextActions
    playing.usesController = playing.usesController.isPlayedWith(actions)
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
