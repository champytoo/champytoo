## What somebody did in front of a display, and how it is done again without them.

import std/[options, strutils, times]
import app/shown_game
import play/doors
import ui/[display, lettering, letters, notices, page]
import world/worlds

# --- Display logs ---
# What somebody did in front of a display, so that it can be done again without one.

type
  EventKind* = enum
    ## What the display said, or what it opened by itself because a name was clicked.
    clicked, nothingClicked, teamOpened, playerOpened, managerOpened, answeredYes, answeredNo
    letterTyped, letterTaken, textAccepted, textGivenUp
    timePassed ## in milliseconds since the last look at the time
    luckChanged ## a page has chosen its photo by chance
  Event* = object
    kind*: EventKind
    value*: int
  DisplayLog* = ref object
    events*: seq[Event]
    next: int ## for whoever goes through it
    time: int ## in milliseconds

proc note*(log: DisplayLog; kind: EventKind; value = 0) =
  ## Without a log nothing is written down.
  if log != nil: log.events.add Event(kind: kind, value: value)

proc note*(log: DisplayLog; answer: bool) = log.note(if answer: answeredYes else: answeredNo)

proc note*(log: DisplayLog; click: Option[int]) =
  if click.isSome: log.note(clicked, click.get) else: log.note(nothingClicked)

proc note*(log: DisplayLog; key: TypedKey) =
  case key.kind
  of addsLetter: log.note(letterTyped, ord(key.letter[0])) # all are plain ones here
  of takesLetter: log.note(letterTaken)
  of accepts: log.note(textAccepted)
  of givesUp: log.note(textGivenUp)
  of needsOtherHelp: discard # no key

proc noteTime*(log: DisplayLog; time: Duration) =
  if log == nil: return
  let now = int(time.inMilliseconds)
  log.note(timePassed, now - log.time)
  log.time = now

func isOver*(log: DisplayLog): bool = log.next == log.events.len

func isNext*(log: DisplayLog; kinds: set[EventKind]): bool =
  not log.isOver and log.events[log.next].kind in kinds

func take*(log: DisplayLog; wanted: set[EventKind]): Event =
  ## What happened next. It has to be something that answers what is asked now.
  if log.isOver: raise newException(ValueError, "the game goes on where the log ends")
  result = log.events[log.next]
  if result.kind notin wanted:
    raise newException(ValueError, "event $1 was $2, but the game asks for $3" %
      [$log.next, $result, $wanted])
  inc log.next

func takeKey*(log: DisplayLog): TypedKey =
  let event = log.take({letterTyped .. textGivenUp})
  case event.kind
  of letterTyped: TypedKey(kind: addsLetter, letter: $char(event.value))
  of letterTaken: TypedKey(kind: takesLetter)
  of textAccepted: TypedKey(kind: accepts)
  else: TypedKey(kind: givesUp)

func takeTime*(log: DisplayLog): Duration =
  log.time += log.take({timePassed}).value
  initDuration(milliseconds = log.time)

# --- Replay display ---
# A display in front of which everything is done again that a log knows of.

type ReplayDisplay* = ref object of Display
  log: DisplayLog
  world: World ## whose luck decides on photos
  game: ShownGame
  doors: Doors ## for names that are clicked

const opened = {teamOpened, playerOpened, managerOpened}

func newReplayDisplay*(lettering: Lettering; log: DisplayLog; world: World): ReplayDisplay =
  ReplayDisplay(lettering: lettering, log: log, world: world)

proc connect*(display: ReplayDisplay; game: ShownGame; doors: Doors) =
  (display.game, display.doors) = (game, doors)

proc takeLuck(display: ReplayDisplay) =
  if display.log.isNext({luckChanged}):
    display.world.random = Random(state: uint32(display.log.take({luckChanged}).value))

proc openNames(display: ReplayDisplay) =
  ## Show the pages of those whose names were clicked meanwhile.
  while display.log.isNext(opened):
    let event = display.log.take(opened)
    case event.kind
    of teamOpened: display.doors.openSquad(ClubId(event.value))
    of playerOpened: display.doors.openPlayer(PlayerId(event.value))
    of managerOpened: display.doors.openManager(ManagerId(event.value))
    else: discard

proc takeClick(display: ReplayDisplay): Option[int] =
  display.openNames
  let event = display.log.take({clicked, nothingClicked})
  if event.kind == clicked: some(event.value) else: none(int)

proc takeAnswer(display: ReplayDisplay): bool =
  display.openNames
  display.log.take({answeredYes, answeredNo}).kind == answeredYes

method show(display: ReplayDisplay; page: Page) = display.takeLuck

method change(display: ReplayDisplay; page: Page) = discard

method addNote(display: ReplayDisplay; page: Page; area: Area) = discard

method forget(display: ReplayDisplay; number: int) = discard

method finish(display: ReplayDisplay) = discard

method letPlayersOpen(display: ReplayDisplay; canOpen: bool) = discard

method letClubsOpen(display: ReplayDisplay; canOpen: bool) = discard

method waitForRelease(display: ReplayDisplay) = discard

method letPass(display: ReplayDisplay; time: Duration) = discard

method ask(display: ReplayDisplay; ignored: Option[int]): int = display.takeClick.get

method askFor(display: ReplayDisplay; patience: Option[Duration]): Option[int] = display.takeClick

method look(display: ReplayDisplay): Option[int] = display.takeClick

method askWhereDropped(display: ReplayDisplay; ranges: DragRanges): Option[int] =
  result = display.takeClick
  display.takeLuck

method isDraggable(display: ReplayDisplay; number: int): bool = display.takeAnswer

method wasRightButton(display: ReplayDisplay): bool = display.takeAnswer

method wasLeftHalf(display: ReplayDisplay): bool = display.takeAnswer

method isPressed(display: ReplayDisplay): bool = display.takeAnswer

method isTold(display: ReplayDisplay; message: Message): bool =
  # The original's `Print` says nothing, so that nobody had to answer.
  message != noPrinter() and display.takeAnswer

method pressedKey(display: ReplayDisplay): Option[char] =
  let click = display.takeClick
  if click.isSome: some(char(click.get)) else: none(char)

method askForKey(display: ReplayDisplay; typed: string): TypedKey = display.log.takeKey

method time(display: ReplayDisplay): Duration = display.log.takeTime

method address(display: ReplayDisplay; message: Message; answers: Answers): Letter =
  display.game.address(message, answers)
