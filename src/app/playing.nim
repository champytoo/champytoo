## The window and the game beside it, until one of them ends.

import std/[monotimes, options, os, sequtils, times]
import ../ui/[areas, controls, draw_commands, languages]
import controller, folders, game_session, loudspeaker, player_input, sdl, steering, window

type Playing = object
  window: ref GameWindow
  session: GameSession
  page: ShownPage ## which the player sees
  controller: Controller
  steering: Steering
  finger: Fingertip
  wheel: Wheel
  leftPage: tuple[number: int; at: float] ## which the wheel has turned last, and when
  mouse: MouseState
  use: DeviceUse
  speaker: Loudspeaker
  pictureFolder: Option[string] ## for screenshots, if not the usual one
  lastChange: MonoTime ## when the player or the game has last done something

const
  busyAfter = initDuration(milliseconds = 250) ## without waiting, the pointer is a football
  dimsAfter = initDuration(minutes = 3)
    ## Some systems do not notice a controller, so the screen stays on for a while after its use.
  turningTime = 0.3 ## seconds that a page is waited for after the wheel has turned the one before
  mostPatience = initDuration(seconds = 5) ## for keeping the game when the player leaves
  glance = 10 ## milliseconds between two looks at a game that is being kept

proc screen(playing: Playing): Screen =
  ## What the controller works with now.
  Screen(page: playing.page, mouse: playing.mouse, typing: playing.session.typing)

proc pace(playing: Playing): Pace =
  ## How soon something can happen that does not wake the window.
  if playing.controller.isMoving or playing.steering.isWaiting or playing.finger.isWaiting: moves
  elif playing.session.silence > DurationZero: computes
  else: asleep

proc interpret(playing: var Playing; events: seq[PlayerEvent]): seq[PlayerEvent] =
  ## What the player asks for. Some keys stand for commands.
  let isTyping = playing.session.typing.isTyping
  result = @[]
  for event in events:
    if event.kind == keyEvent and event.code.isQuitting(isTyping):
      result.add quitCommand.begin
      continue
    let meant = playing.steering.steer(event, isTyping, playing.use.isController)
    for followed in playing.use.follow(meant, playing.mouse):
      if followed.kind != touchEvent: result.add followed
      else: result.add playing.finger.move(followed.touch, playing.page)

proc takeScreenshot(playing: var Playing) =
  ## Save what the window shows, and tell where it is. That is not on the next one.
  playing.window[].hideNote
  let folder = playing.pictureFolder.get(otherwise = screenshotFolder())
  let name = appName & now().format("'-'yyyyMMdd-HHmmss'.png'")
  try:
    createDir(folder)
    playing.window[].savePicture(folder / name)
    playing.window[].showNote(tr("Saved to {path}", path = folder / name),
                              short = tr("Saved to {path}", path = folder.lastPathPart / name))
  except SdlError, OSError, IOError:
    playing.window[].showNote(tr"The screenshot could not be saved")

proc perform(playing: var Playing; command: Command) =
  ## Do what a command asks of the window. If the system does not let it, the game just goes on.
  try:
    case command
    of fullScreenCommand: playing.window[].fillScreen(not playing.window[].state.fillsScreen)
    of screenshotCommand: playing.takeScreenshot
    of quitCommand: playing.session.quit
    else: discard
  except SdlError, OSError, IOError: discard

proc turnWheel(playing: var Playing; roll: Roll): seq[PlayerEvent] =
  ## What the wheel does. While the next page is on its way, it does not turn the old one again, as
  ## something else may be there by then.
  let turn = playing.wheel.turn(roll)
  let changed = playing.screen.changeHere(turn)
  if changed.isSome: return changed.get
  let isLeft = playing.page.number == playing.leftPage.number and
    roll.at - playing.leftPage.at < turningTime
  if turn.page.isNone or isLeft: return @[]
  playing.leftPage = (playing.page.number, roll.at)
  playing.controller.turnPage(playing.screen, turn.page.get)

proc act(playing: var Playing; events: seq[PlayerEvent]) =
  ## Do what the player asks. Most of what a controller asks for is done with mouse and keys.
  for event in events:
    case event.kind
    of mouseEvent:
      playing.mouse = event.mouse
      playing.session.sendMouse(event.mouse)
    of wheelEvent: playing.act(playing.turnWheel(event.roll))
    of keyEvent: playing.session.sendKey(event.code)
    of commandBegun:
      playing.perform(event.command)
      playing.act(playing.controller.press(playing.screen, event.command))
    of commandEnded: playing.act(playing.controller.release(playing.screen, event.command))
    of stickMoved: playing.controller.moveStick(event.stick)
    of gamepadRemoved: playing.act(playing.controller.letGo(playing.screen))
    of windowLeft: discard
    of windowClosed: playing.session.leave
    of steeringPressed, steeringReleased, touchEvent: discard
      # `steering.nim` has put others in their place

func selected(playing: Playing): Option[Area] =
  ## What is to glow, if anything: only who plays with the controller needs it.
  if not playing.use.isController: return none(Area)
  let control = playing.controller.findSelected(playing.screen)
  if control.isNone: none(Area)
  elif control.get.landing.isSome: control.get.landing
  else: some(control.get.area)

func hasPointer(playing: Playing): bool =
  ## Is the pointer shown? Nobody needs it who goes from one control to the next, and sees the glow,
  ## or who has a finger there.
  not (playing.use.isFinger or playing.use.isController) or playing.controller.needsPointer

func atEnd(area: Area): MouseState =
  ## A place for the football, where it covers as little as possible of a button's text.
  const gap = 4 ## to the right edge of the button
  MouseState(x: area.x + area.width - pointerSize - gap,
             y: area.y + (area.height - pointerSize) div 2)

proc showWhatIsNext(playing: var Playing) =
  ## Show the pointer, or let the selected control glow. While the game computes, there is a
  ## football in the place of either.
  let isBusy = playing.session.silence > busyAfter
  let selected = playing.selected
  playing.window[].select(if isBusy: none(Area) else: selected)
  let pointer = if playing.hasPointer: some(playing.mouse)
                elif isBusy and selected.isSome: some(selected.get.atEnd)
                elif isBusy: some(playing.mouse)
                else: none(MouseState)
  playing.window[].showPointer(pointer, isBusy)

func canRepeat(playing: Playing): bool =
  ## Has the player selected a button that counts again and again as long as it is held?
  let control = playing.controller.findSelected(playing.screen)
  playing.use.isController and control.isSome and control.get.repeats

proc showNews(playing: var Playing) =
  ## Show what the game has drawn since the last time. On a new page the right thing is selected
  ## before the player sees it.
  let news = playing.session.takeNews
  let isNew = news.page.number != playing.page.number
  playing.page = news.page
  if isNew or news.drawings.len > 0: playing.lastChange = getMonoTime()
  playing.window[].paint(news.drawings)
  playing.window[].fulfill(news.page.wishes)
  if isNew or playing.session.silence == DurationZero: # else the page is an old one
    playing.act(playing.controller.rest(playing.screen, playing.use.isController))
  playing.showWhatIsNext
  playing.window[].refresh

proc agreeWithGame(playing: var Playing) =
  ## The player can fill the screen in the options too, and pages tell what the window is like.
  let wish = playing.session.takeScreenWish
  if wish.isSome: playing.window[].fillScreen(wish.get)
  playing.session.tell(playing.window[].state)

proc letPass(playing: var Playing; seconds: float) =
  ## Go on with what happens by itself.
  playing.window[].letPass(seconds)
  playing.act(playing.steering.update(seconds, playing.canRepeat))
  playing.act(playing.finger.update(seconds, playing.page))
  playing.act(playing.controller.update(playing.screen, seconds))

proc watchScreen(playing: var Playing; events: seq[PlayerEvent]; dimsAfter: Duration) =
  ## Let the screen go dark while nothing happens, to save power. A match that is played keeps it on
  ## by what it shows. The stick of a controller that lies there can tremble, so that alone does
  ## not count.
  if playing.controller.isMoving or events.anyIt(it.kind != stickMoved):
    playing.lastChange = getMonoTime()
  playing.window[].letDim(getMonoTime() - playing.lastChange > dimsAfter)

proc goOn(playing: var Playing; dimsAfter: Duration): Ending =
  ## Go on until the game ends, and return why. When the player closes the window, the game gets
  ## some time to keep what was played, unless they close it again.
  var leaveBy: Option[MonoTime]
  var lastTime = getMonoTime()
  while true:
    playing.window[].letType(playing.session.typing.isTyping)
    let news = playing.window[].nextEvents(playing.pace)
    # The time that has gone by was before them, and can have been long.
    let now = getMonoTime()
    playing.letPass((now - lastTime).inMicroseconds.float / 1_000_000)
    lastTime = now
    playing.session.tell(playing.window[].state) # The device comes before what it is used for.
    let events = playing.interpret(news)
    playing.act(events)
    if events.anyIt(it.kind == windowClosed):
      if leaveBy.isSome: return Ending(reason: left)
      leaveBy = some(now + mostPatience)
    if leaveBy.isSome and now > leaveBy.get: return Ending(reason: left)
    playing.agreeWithGame
    if playing.session.ending.isSome: break
    playing.showNews
    playing.watchScreen(events, dimsAfter)
    playing.speaker.play(playing.session.takeSounds)
  playing.session.ending.get

proc letKeep(session: GameSession) =
  ## Give the game some time to keep what was played.
  session.leave
  let ending = getMonoTime() + mostPatience
  while session.ending.isNone and getMonoTime() < ending: sleep(glance)

proc play*(window: ref GameWindow; session: GameSession; dimsAfter = dimsAfter;
           pictureFolder = none(string)): Ending =
  ## Play the game until it ends, and return why. If the window fails, such as when the graphics
  ## card is gone, that is raised, but the game is kept first.
  var playing = Playing(window: window, session: session, mouse: restingMouse(),
                        lastChange: getMonoTime(), pictureFolder: pictureFolder)
  defer: playing.speaker.close
  session.wakeWith(wakeWindow)
  result =
    try: playing.goOn(dimsAfter)
    except Exception:
      session.letKeep
      raise
  if session.ending.isNone: session.reportIfStuck
