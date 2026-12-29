## A display for somebody who watches matches to their end, with a clock that goes on by itself.
## They leave each page at once, say yes to all questions, and remember what was written.

import std/[options, strutils, times]
import ui/[display, lettering, letters, page, page_parts]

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
