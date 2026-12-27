## All that a game learns from outside, written down so that it can go through the same once more.
##
## That is how a game goes on at the very page where the window was closed: it begins with the world
## of some moment before, and then everything since happens again. Nobody has to wait for it, as the
## time that passed is written down too, and only the computing is really done again.

import std/[options, times]
import ../ui/mouse
import player_input

type
  NoteKind = enum
    timeNote, nothingNote, mouseNote, keyNote
  Note* = object
    ## One answer from outside.
    kind: NoteKind
    time: int ## in nanoseconds
    mouse: MouseState
    code: uint16 ## of a key
  Journal* = ref object of InputSource
    source: InputSource ## where the answers come from while they are new
    notes*: seq[Note]
    place: int ## of the next note to be repeated; behind them all if everything is new
    lead: Duration ## that this clock is ahead of the source's
    hasLeft: bool ## the player has closed the window, so nothing counts any more

func newJournal*(source: InputSource): Journal = Journal(source: source)

func isRepeating*(journal: Journal): bool = journal.place < journal.notes.len
  ## Does everything happen as it did before?

func beginAnew*(journal: Journal) =
  ## Forget what was until now.
  journal.notes.setLen(0)
  journal.place = 0

func repeat*(journal: Journal; notes: seq[Note]) =
  ## Let all this happen again, and then go on with what is new.
  journal.notes = notes
  journal.place = 0

func write(journal: Journal; note: Note) =
  if journal.hasLeft: return
  journal.notes.add note
  journal.place = journal.notes.len

proc takeNote(journal: Journal; kinds: set[NoteKind]): Option[Note] =
  ## What was answered to the same question then. If the game asks for something else than it did,
  ## nobody knows what the player wants now, so the rest is forgotten.
  if not journal.isRepeating: return
  let note = journal.notes[journal.place]
  if note.kind notin kinds:
    journal.notes.setLen(journal.place)
    return
  inc journal.place
  if note.kind == timeNote:
    journal.lead = initDuration(nanoseconds = note.time) - journal.source.time
  some(note)

method time*(journal: Journal): Duration =
  let note = journal.takeNote({timeNote})
  if note.isSome: return initDuration(nanoseconds = note.get.time)
  result = journal.source.time + journal.lead
  journal.write Note(kind: timeNote, time: int(result.inNanoseconds))

func toNote(input: Option[PlayerInput]): Note =
  if input.isNone: return Note(kind: nothingNote)
  case input.get.kind
  of mouseInput: Note(kind: mouseNote, mouse: input.get.mouse)
  of keyInput: Note(kind: keyNote, code: input.get.code)
  of leaveInput: Note(kind: nothingNote)

func toInput(note: Note): Option[PlayerInput] =
  case note.kind
  of mouseNote: some(PlayerInput(kind: mouseInput, mouse: note.mouse))
  of keyNote: some(PlayerInput(kind: keyInput, code: note.code))
  of nothingNote, timeNote: none(PlayerInput)

method next*(journal: Journal; patience: Option[Duration]): Option[PlayerInput] =
  let note = journal.takeNote({nothingNote, mouseNote, keyNote})
  if note.isSome: return note.get.toInput
  result = journal.source.next(patience)
  if result.isSome and result.get.kind == leaveInput: journal.hasLeft = true
  journal.write result.toNote
