## A display for somebody who clicks what was planned, and remembers every page.

import std/[deques, options]
import ui/[display, game_fonts, letters, page]

type ReaderDisplay* = ref object of Display
  answers*: Deque[int]
  seen*: seq[Page]

proc newReader*(clicks: openArray[int]): ReaderDisplay =
  ReaderDisplay(lettering: readGameFonts().measure, answers: clicks.toDeque)

method show(display: ReaderDisplay; page: Page) = display.seen.add page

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
