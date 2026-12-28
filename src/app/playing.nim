## The window and the game beside it, until one of them ends.

import std/[monotimes, options, os, sequtils, times]
import ../ui/[areas, controls, mouse]
import controller, folders, game_session, keyboard, player_action, steering, window

type Playing = object
  window: ref GameWindow
  session: GameSession
  page: ShownPage ## which the player sees
  controller: Controller
  steering: Steering
  mouse: MouseState
  hasGlow: bool ## around what the controller has selected
  usesController: bool ## or the keys that stand for it

const
  busyAfter = initDuration(milliseconds = 250) ## without waiting, the pointer says "busy"
  mostPatience = initDuration(seconds = 5) ## for keeping the game when the player leaves

proc screen(playing: Playing): Screen =
  ## What the controller works with now.
  Screen(page: playing.page, mouse: playing.mouse, typing: playing.session.typing)

proc nextActions(playing: var Playing): seq[PlayerAction] =
  ## What the player does. One key means the same as closing the window, and others are the buttons
  ## of a controller.
  let isTyping = playing.session.typing.isTyping
  result = @[]
  for action in playing.window[].nextActions:
    if action.kind == keyAction and action.code.isLeaving(isTyping):
      result.add PlayerAction(kind: leaveAction)
      continue
    let meant = playing.steering.steer(action, isTyping, playing.usesController)
    playing.usesController = playing.usesController.isPlayedWith(meant)
    result.add meant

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
    of folderAction: playing.session.sendFolder(action.answer)
    of steeringPressed, steeringReleased: discard # `steering.nim` has put others in their place

func selected(playing: Playing; isBusy: bool): Option[Area] =
  ## What is to glow, if anything: only who plays with the controller needs it.
  if not (playing.hasGlow and playing.usesController) or isBusy: return none(Area)
  let control = playing.controller.findSelected(playing.screen)
  if control.isSome:
    some(area(control.get.x, control.get.y, control.get.width, control.get.height))
  else: none(Area)

proc showNews(playing: var Playing) =
  ## Show what the game has drawn since the last time. On a new page the right thing is selected
  ## before the player sees it.
  let news = playing.session.takeNews
  let isNew = news.page.number != playing.page.number
  playing.page = news.page
  playing.window[].paint(news.drawings)
  if isNew or playing.session.silence == DurationZero: # else the page is an old one
    playing.act(playing.controller.rest(playing.screen, playing.usesController))
  let isBusy = playing.session.silence > busyAfter
  playing.window[].select(playing.selected(isBusy))
  playing.window[].showPointer(playing.mouse, isBusy)
  let question = playing.session.takeFolderQuestion
  if question.isSome: playing.window[].askForFolder(question.get)
  playing.window[].refresh

proc play*(window: ref GameWindow; session: GameSession; hasGlow = true): Ending =
  ## Go on until the game ends, and return why. When the player leaves it gets some time to keep
  ## what was played, unless they close the window again.
  var playing = Playing(window: window, session: session, mouse: restingMouse(), hasGlow: hasGlow)
  var leaveBy: Option[MonoTime]
  var lastTime = getMonoTime()
  while true:
    let now = getMonoTime()
    let actions = playing.nextActions
    playing.act(actions)
    let seconds = (now - lastTime).inMicroseconds.float / 1_000_000
    playing.window[].letPass(seconds)
    playing.act(playing.controller.update(playing.screen, seconds))
    lastTime = now
    if actions.anyIt(it.kind == leaveAction):
      if leaveBy.isSome: return Ending(reason: left)
      leaveBy = some(now + mostPatience)
    if leaveBy.isSome and now > leaveBy.get: return Ending(reason: left)
    if session.ending.isSome: break
    playing.showNews
  session.ending.get
