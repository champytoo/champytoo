## What somebody did in front of a display, so that it can be done again without one.

import std/[options, strutils, times]
import ui/display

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
