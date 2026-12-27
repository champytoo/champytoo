## The original as the window sees it: a picture, and somewhere to send input.
##
## It runs beside the window, so that the window never waits for it.

import std/[atomics, locks, monotimes, options, times]
import ../host/[clock, computer, controls, current_game, disk, drawing, input, original, text_field]
import autosave, drawing_queue, game_session, idleness, player_input
export game_session

type
  Session* = ref object of GameSession
    original: Original
    inputs: Channel[PlayerInput] ## from the window to the original
    events: Channel[string] ## what happened, from the original to the window
    askedAt: Atomic[int64] ## when the original last asked for input
    asking, timing: Idleness
    drawings: DrawingQueue ## what it has drawn, to be painted
    typing: Typing
    autosave: Option[Autosave]
    isLeaving: bool
    turn: Lock ## held to look at the typing or change it

  SessionOptions* = object
    original*: OriginalOptions
    autosavePath*: string ## no autosaves without
    resume* = true ## go on from the last autosave

const
  longSilence = initDuration(milliseconds = 100)
    ## without a request the original computes, and finishes no picture meanwhile

proc finishPicture(session: Session) =
  ## The original has finished drawing, for it waits. At any other moment the picture could be half
  ## drawn.
  session.askedAt.store(getMonoTime().ticks)
  session.drawings.finish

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
  withLock session.turn: session.typing = session.original.computer.readTyping
  session.finishPicture
  session.asking.note(getMonoTime())
  if session.asking.isIdle: session.asking.rest
  while (let (waiting, input) = session.inputs.tryRecv; waiting):
    case input.kind
    of mouseInput: session.original.computer.input.moveMouse(input.mouse)
    of keyInput: session.original.computer.input.pressKey(input.code)
    of leaveInput: session.isLeaving = true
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
  result.inputs.open
  result.events.open
  result.drawings.init
  let session {.cursor.} = result
  GC_ref(session) # the original's thread uses it for as long as the app runs
  let computer = result.original.computer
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

proc forgetAutosave*(session: Session) =
  ## Start at the front menu the next time.
  if session.autosave.isSome: session.autosave.get.setAside

method send(session: Session; input: PlayerInput) = session.inputs.send(input)

method takeDrawings(session: Session): seq[DrawCommand] =
  ## While the original computes for long, up to what is on its screen, for that shows how far it
  ## has got.
  session.drawings.take(unfinished = session.silence > longSilence)

method controls(session: Session): seq[Control] = session.original.computer.memory.readControls

method typing(session: Session): Typing =
  withLock session.turn: result = session.typing

method silence(session: Session): Duration =
  initDuration(nanoseconds = getMonoTime().ticks - session.askedAt.load)

method nextEvent(session: Session): Option[string] =
  let (waiting, text) = session.events.tryRecv
  if waiting: some(text) else: none(string)

method ending(session: Session): Option[Ending] = session.original.finalEnding
