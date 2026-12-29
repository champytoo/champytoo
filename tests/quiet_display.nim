## A display that nobody looks at. Whoever asks something there gets an answer at once.

import std/[options, sequtils]
import ui/[display, lettering, letters, notices, page, page_parts]

type QuietDisplay* = ref object of Display
  isRead*: bool ## Is there somebody who has to read what comes?
  numbers: seq[int] ## of what can be clicked on the page that is shown
  count*: int ## of the pages so far

func newQuietDisplay*(lettering: Lettering; isRead = false): QuietDisplay =
  QuietDisplay(lettering: lettering, isRead: isRead)

method show(display: QuietDisplay; page: Page) =
  display.numbers = page.targets.mapIt(it.number)
  inc display.count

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
