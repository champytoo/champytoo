## Displays for tests: one that nobody looks at, and two for somebody who plans or only watches.

import std/[deques, options, sequtils, strutils, times, unicode]
import ui/[display, lettering, messages, notices, page, page_parts]

# --- Quiet display ---
# A display that nobody looks at. Whoever asks something there gets an answer at once.

type QuietDisplay* = ref object of Display
  isRead*: bool ## Is there somebody who has to read what comes?
  numbers: seq[int] ## of what can be clicked on the page that is shown
  count*: int ## of the pages so far, and of their changes

func newQuietDisplay*(lettering: Lettering; isRead = false): QuietDisplay =
  QuietDisplay(lettering: lettering, isRead: isRead)

method show(display: QuietDisplay; page: Page) =
  page.refuseRepeats
  display.numbers = page.targets.mapIt(it.number)
  inc display.count

method change(display: QuietDisplay; page: Page) =
  display.numbers = concat(display.numbers, page.targets.mapIt(it.number)).deduplicate
  inc display.count # else the next answer would be the same

func targets*(display: QuietDisplay): seq[int] = display.numbers
  ## What can be clicked now.

method addNote(display: QuietDisplay; page: Page; area: Area) = discard

method isTold(display: QuietDisplay; message: Message): bool = display.isRead

method address(display: QuietDisplay; message: Message; answers: Answers): Letter =
  message.address(answers)

method ask(display: QuietDisplay; ignored: Option[int]): int =
  ## Leave the page if that is possible, and say yes or no in turn.
  if doneTarget in display.numbers: doneTarget
  else: display.numbers[display.count mod display.numbers.len]

# --- Reader display ---
# A display for somebody who clicks what was planned, and remembers every page.

type ReaderDisplay* = ref object of Display
  answers*: Deque[int]
  seen*: seq[Page]

proc newReader*(clicks: openArray[int]): ReaderDisplay =
  ReaderDisplay(lettering: readGameFonts().measure, answers: clicks.toDeque)

method show(display: ReaderDisplay; page: Page) =
  page.refuseRepeats
  display.seen.add page

method change(display: ReaderDisplay; page: Page) = display.seen.add page

method ask(display: ReaderDisplay; ignored: Option[int]): int = display.answers.popFirst

method askWhereDropped(display: ReaderDisplay; ranges: DragRanges): Option[int] =
  some(display.answers.popFirst)

method isDraggable(display: ReaderDisplay; number: int): bool =
  for i in countdown(display.seen.high, 0):
    for target in display.seen[i].targets:
      if target.number == number: return target.isDraggable
  false

method address(display: ReaderDisplay; message: Message; answers: Answers): Letter =
  Letter(heading: message.heading & " " & $int(message.team), title: message.title,
         text: message.text, answers: answers)

type NamingReader* = ref object of ReaderDisplay
  ## One who also types names, and sees questions as a player does.
  names*: Deque[string]
  offered*: seq[string] ## what was there already each time that they began to type
  isTyping: bool

method askForKey(display: NamingReader; typed: string): TypedKey =
  ## Type the next name in place of what is there.
  if not display.isTyping: display.offered.add typed
  let name = display.names[0]
  display.isTyping = typed != name
  if typed == name:
    discard display.names.popFirst
    TypedKey(kind: accepts)
  elif name.startsWith(typed):
    TypedKey(kind: addsLetter, letter: $name.runeAt(typed.len))
  else: TypedKey(kind: takesLetter)

method address(display: NamingReader; message: Message; answers: Answers): Letter =
  message.address(answers)

func texts*(page: Page): seq[string] =
  page.strokes.filterIt(it.kind == textStroke).mapIt(it.text)

# --- Quick watcher ---
# A display for somebody who watches matches to their end, with a clock that goes on by itself.
# They leave each page at once, say yes to all questions, and remember what was written.

type QuickWatcher* = ref object of Display
  pages*: seq[string]
  notes*: seq[string] ## the same of the notes over a page
  atPage*: proc () {.gcsafe.} ## what else happens whenever a page opens
  key*: Option[char] ## that they press once during a match
  isAsked: bool ## something that is answered with yes or no
  now: Duration

const moment = initDuration(milliseconds = 2) ## between two looks at the clock

proc newQuickWatcher*(): QuickWatcher = QuickWatcher(lettering: readGameFonts().measure)

proc hasRead*(watcher: QuickWatcher; text: string): bool =
  for page in watcher.pages:
    if text in page: return true
  false

method show(watcher: QuickWatcher; page: Page) =
  page.refuseRepeats
  watcher.pages.add $page.strokes
  if watcher.atPage != nil: watcher.atPage()

method change(watcher: QuickWatcher; page: Page) = watcher.pages.add $page.strokes

method addNote(watcher: QuickWatcher; page: Page; area: Area) =
  for stroke in page.strokes:
    if stroke.kind == textStroke: watcher.notes.add stroke.text

method finish(watcher: QuickWatcher) = discard

method isPressed(watcher: QuickWatcher): bool = false

method pressedKey(watcher: QuickWatcher): Option[char] =
  result = watcher.key
  watcher.key.reset

method time(watcher: QuickWatcher): Duration =
  watcher.now += moment
  watcher.now

method letPass(watcher: QuickWatcher; time: Duration) = watcher.now += time

method ask(watcher: QuickWatcher; ignored: Option[int]): int =
  result = if watcher.isAsked: yesTarget else: doneTarget
  watcher.isAsked = false

method look(watcher: QuickWatcher): Option[int] =
  ## The button is let go before each click.
  watcher.now += moment
  if (watcher.now.inMilliseconds div moment.inMilliseconds) mod 2 == 0: some(doneTarget)
  else: none(int)

method waitForRelease(watcher: QuickWatcher) = discard

method address(watcher: QuickWatcher; message: Message; answers: Answers): Letter =
  watcher.isAsked = answers == yesOrNo
  Letter(title: message.title, text: message.text, answers: answers)
