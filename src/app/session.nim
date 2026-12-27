## The original as the window sees it: a picture, and somewhere to send input.
##
## It runs beside the window, so that the window never waits for it.

import std/[atomics, locks, monotimes, options, times]
import ../host/[clock, computer, controls, current_game, disk, drawing, graphics_card, input,
    original, text_field]
import autosave, drawing_queue, idleness

type
  MessageKind = enum
    mouseMessage, keyMessage, leaveMessage
  Message = object
    case kind: MessageKind
    of mouseMessage: mouse: MouseState
    of keyMessage: code: uint16
    of leaveMessage: discard
  Session* = ref object
    original: Original
    messages: Channel[Message] ## from the window to the original
    events: Channel[string] ## what happened, from the original to the window
    askedAt: Atomic[int64] ## when the original last asked for input
    asking, timing: Idleness
    drawings: DrawingQueue ## what it has drawn, to be painted
    shown: tuple[picture: Picture, palette: Palette] ## the last finished picture
    shownAt: MonoTime
    typingNext: Typing ## for the next request, which only the original's thread knows of
    typing: Typing
    autosave: Option[Autosave]
    isLeaving: bool
    turn: Lock ## held to look at the shown picture or change it

  SessionOptions* = object
    original*: OriginalOptions
    autosavePath*: string ## no autosaves without
    resume* = true ## go on from the last autosave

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
  session.drawings.finish
  if now - session.shownAt > pictureGap:
    session.shownAt = now
    session.takePicture

proc save(session: Session) =
  ## Keep the game. A full disk is no reason to end it.
  try: session.autosave.get.save(session.original, getMonoTime())
  except IOError, OSError:
    session.events.send("the autosave failed: " & getCurrentExceptionMsg())

proc keepGame(session: Session) =
  ## Autosave when it is time to, or when the player leaves.
  let computer = session.original.computer
  if session.autosave.isSome and
      (session.isLeaving or session.autosave.get.isDue(computer, getMonoTime())):
    computer.whenAnswered(proc () =
      session.save
      if session.isLeaving: computer.stop(left))
  elif session.isLeaving: computer.stop(left)

proc giveInput(session: Session) =
  ## The original asks for input: hand on what came from the window.
  withLock session.turn: session.typing = move session.typingNext
  session.finishPicture
  session.asking.note(getMonoTime())
  if session.asking.isIdle: session.asking.rest
  while (let (waiting, message) = session.messages.tryRecv; waiting):
    case message.kind
    of mouseMessage: session.original.computer.input.moveMouse(message.mouse)
    of keyMessage: session.original.computer.input.pressKey(message.code)
    of leaveMessage: session.isLeaving = true
  session.keepGame

proc rest(session: Session) =
  ## The original reads the time. That is how it waits during a match, without asking for input.
  session.timing.note(getMonoTime())
  if session.timing.isIdle:
    session.finishPicture
    session.timing.rest

proc useAutosave(session: Session; path: string; resume: bool): bool =
  ## Autosave to `path` from now on, and go on from there if the player wants to `resume`.
  let computer = session.original.computer
  session.autosave = some(newAutosave(path, getMonoTime()))
  computer.onSaved(proc (computer: Computer) = session.autosave.get.playerSaved = true)
  if resume: session.autosave.get.restore(computer)
  else:
    session.autosave.get.setAside
    false

proc startSession*(disk: Disk; options = SessionOptions()): Session =
  ## Start the original, or go on from its autosave.
  result = Session(original: newOriginal(disk, newPlayersClock(), options.original))
  initLock(result.turn)
  result.messages.open
  result.events.open
  result.drawings.init
  let session {.cursor.} = result
  GC_ref(session) # the original's thread uses it for as long as the app runs
  let computer = result.original.computer
  computer.onTyping(proc (typing: Typing) = session.typingNext = typing)
  computer.onRequest = proc (computer: Computer) = session.giveInput
  computer.onTime = proc (computer: Computer) = session.rest
  computer.onEvent = proc (text: string) = session.events.send(text)
  let drawing = computer.followDrawing(proc (command: sink DrawCommand) =
    session.drawings.add command)
  if options.autosavePath.len > 0 and session.useAutosave(options.autosavePath, options.resume):
    drawing.reportEverything(computer)
    session.drawings.add DrawCommand(kind: showCommand, canvas: shownScreen)
    session.drawings.finish # without the pointer that the original has drawn on its screen
  result.original.start

proc sendMouse*(session: Session; mouse: MouseState) =
  ## The mouse is somewhere else, or its buttons are.
  session.messages.send Message(kind: mouseMessage, mouse: mouse)

proc sendKey*(session: Session; code: uint16) =
  ## A key was pressed: its BIOS code.
  session.messages.send Message(kind: keyMessage, code: code)

proc leave*(session: Session) =
  ## Let the original keep the game and end, as soon as it asks for input.
  session.messages.send Message(kind: leaveMessage)

proc nextEvent*(session: Session): Option[string] =
  ## The next notable thing that happened in the original, for a log.
  let (waiting, text) = session.events.tryRecv
  if waiting: some(text) else: none(string)

proc silence*(session: Session): Duration =
  ## For how long the original has not asked for input: it computes.
  initDuration(nanoseconds = getMonoTime().ticks - session.askedAt.load)

proc typing*(session: Session): Typing =
  ## Is the player typing a text, and what was the last letter?
  withLock session.turn: result = session.typing

proc controls*(session: Session): seq[Control] =
  ## What can be clicked now.
  session.original.computer.memory.readControls

proc ending*(session: Session): Option[Ending] =
  ## Why the original has ended, if it has.
  session.original.finalEnding

proc forgetAutosave*(session: Session) =
  ## Start at the front menu the next time.
  if session.autosave.isSome: session.autosave.get.setAside

proc takeDrawings*(session: Session): seq[DrawCommand] =
  ## What the original has drawn since the last time, up to a whole picture. While it computes for
  ## long, up to what is on its screen, for that shows how far it has got.
  session.drawings.take(unfinished = session.silence > longSilence)

proc look*(session: Session; picture: var Picture; palette: var Palette) =
  ## Copy the last finished picture. While the original computes for long, copy what is on its
  ## screen, for that shows how far it has got.
  if session.silence > longSilence: session.takePicture
  withLock session.turn: (picture, palette) = session.shown
