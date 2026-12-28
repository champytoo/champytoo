## The window and the game beside it, until one of them ends.

import std/[monotimes, options, os, sequtils, times]
import ../ui/[areas, controls, mouse]
import controller, folders, game_session, keyboard, player_event, steering, window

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

proc nextEvents(playing: var Playing): seq[PlayerEvent] =
  ## What the player does. One key means the same as closing the window, and others stand for
  ## commands.
  let isTyping = playing.session.typing.isTyping
  result = @[]
  for event in playing.window[].nextEvents:
    if event.kind == keyEvent and event.code.isLeaving(isTyping):
      result.add quitCommand.begin
      continue
    let meant = playing.steering.steer(event, isTyping, playing.usesController)
    playing.usesController = playing.usesController.isPlayedWith(meant)
    result.add meant

proc perform(playing: var Playing; command: Command) =
  ## Do what a command asks of the window.
  case command
  of fullScreenCommand: playing.window[].toggleFullscreen
  of pictureCommand: playing.window[].switchPicture
  of screenshotCommand:
    playing.window[].savePicture(
      saveFolder() / now().format("'picture-'yyyyMMdd-HHmmss'.png'"))
  of quitCommand: playing.session.leave
  else: discard

proc act(playing: var Playing; events: seq[PlayerEvent]) =
  ## Do what the player asks. Most of what a controller asks for is done with mouse and keys.
  for event in events:
    case event.kind
    of mouseEvent:
      playing.mouse = event.mouse
      playing.session.sendMouse(event.mouse)
    of keyEvent: playing.session.sendKey(event.code)
    of commandBegun:
      playing.perform(event.command)
      playing.act(playing.controller.press(playing.screen, event.command))
    of commandEnded: playing.act(playing.controller.release(playing.screen, event.command))
    of stickMoved: playing.controller.moveStick(event.stick)
    of gamepadRemoved: playing.act(playing.controller.letGo(playing.screen))
    of folderEvent: playing.session.sendFolder(event.answer)
    of steeringPressed, steeringReleased: discard # `steering.nim` has put others in their place

func selected(playing: Playing; isBusy: bool): Option[Area] =
  ## What is to glow, if anything: only who plays with the controller needs it.
  if not (playing.hasGlow and playing.usesController) or isBusy: return none(Area)
  let control = playing.controller.findSelected(playing.screen)
  if control.isSome:
    some(area(control.get.x, control.get.y, control.get.width, control.get.height))
  else: none(Area)

func canRepeat(playing: Playing): bool =
  ## Has the player selected a button that counts again and again as long as it is held?
  let control = playing.controller.findSelected(playing.screen)
  playing.usesController and control.isSome and control.get.repeats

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
    let events = playing.nextEvents
    playing.act(events)
    let seconds = (now - lastTime).inMicroseconds.float / 1_000_000
    playing.window[].letPass(seconds)
    playing.act(playing.steering.update(seconds, playing.canRepeat))
    playing.act(playing.controller.update(playing.screen, seconds))
    lastTime = now
    if events.anyIt(it.kind == commandBegun and it.command == quitCommand):
      if leaveBy.isSome: return Ending(reason: left)
      leaveBy = some(now + mostPatience)
    if leaveBy.isSome and now > leaveBy.get: return Ending(reason: left)
    if session.ending.isSome: break
    playing.showNews
  session.ending.get
