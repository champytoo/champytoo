## The original as the window sees it: a picture, and somewhere to send input.
##
## It runs beside the window, so that the window never waits for it.

import std/[atomics, locks, monotimes, options, times]
import ../host/[clock, computer, controls, disk, graphics_card, input, original]
import idleness

type
  MessageKind = enum
    mouseMessage, keyMessage
  Message = object
    case kind: MessageKind
    of mouseMessage: mouse: MouseState
    of keyMessage: code: uint16
  Session* = ref object
    original: Original
    messages: Channel[Message] ## from the window to the original
    events: Channel[string] ## what happened, from the original to the window
    askedAt: Atomic[int64] ## when the original last asked for input
    asking, timing: Idleness
    shown: tuple[picture: Picture, palette: Palette] ## the last finished picture
    shownAt: MonoTime
    turn: Lock ## held to look at the shown picture or change it

const
  pictureGap = initDuration(milliseconds = 4) ## between pictures; a window shows 60 to 120 a second
  longSilence = initDuration(milliseconds = 100)
    ## without a request the original computes, and finishes no picture meanwhile

proc takePicture(session: Session) =
  ## Show the window what is on the original's screen now.
  template card: untyped = session.original.computer.card
  withLock session.turn:
    card.copyPicture(session.original.computer.memory, session.shown.picture)
    session.shown.palette = card.readPalette

proc finishPicture(session: Session) =
  ## The original has finished drawing, for it waits. At any other moment the picture could be half
  ## drawn.
  let now = getMonoTime()
  session.askedAt.store(now.ticks)
  if now - session.shownAt > pictureGap:
    session.shownAt = now
    session.takePicture

proc giveInput(session: Session) =
  ## The original asks for input: hand on what came from the window.
  session.finishPicture
  session.asking.note(getMonoTime())
  if session.asking.isIdle: session.asking.rest
  while (let (waiting, message) = session.messages.tryRecv; waiting):
    case message.kind
    of mouseMessage: session.original.computer.input.moveMouse(message.mouse)
    of keyMessage: session.original.computer.input.pressKey(message.code)

proc rest(session: Session) =
  ## The original reads the time. That is how it waits during a match, without asking for input.
  session.timing.note(getMonoTime())
  if session.timing.isIdle:
    session.finishPicture
    session.timing.rest

proc startSession*(disk: Disk): Session =
  ## Start the original.
  result = Session(original: newOriginal(disk, newPlayersClock()))
  initLock(result.turn)
  result.messages.open
  result.events.open
  let session {.cursor.} = result # or the two would keep each other in memory
  let computer = result.original.computer
  computer.onRequest = proc (computer: Computer) = session.giveInput
  computer.onTime = proc (computer: Computer) = session.rest
  computer.onEvent = proc (text: string) = session.events.send(text)
  result.original.start

proc sendMouse*(session: Session; mouse: MouseState) =
  ## The mouse is somewhere else, or its buttons are.
  session.messages.send Message(kind: mouseMessage, mouse: mouse)

proc sendKey*(session: Session; code: uint16) =
  ## A key was pressed: its BIOS code.
  session.messages.send Message(kind: keyMessage, code: code)

proc nextEvent*(session: Session): Option[string] =
  ## The next notable thing that happened in the original, for a log.
  let (waiting, text) = session.events.tryRecv
  if waiting: some(text) else: none(string)

proc silence*(session: Session): Duration =
  ## For how long the original has not asked for input: it computes.
  initDuration(nanoseconds = getMonoTime().ticks - session.askedAt.load)

proc controls*(session: Session): seq[Control] =
  ## What can be clicked now.
  session.original.computer.memory.readControls

proc ending*(session: Session): Option[Ending] =
  ## Why the original has ended, if it has.
  session.original.finalEnding

proc look*(session: Session; picture: var Picture; palette: var Palette) =
  ## Copy the last finished picture. While the original computes for long, copy what is on its
  ## screen, for that shows how far it has got.
  if session.silence > longSilence: session.takePicture
  withLock session.turn: (picture, palette) = session.shown
