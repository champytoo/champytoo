## A page to type a text, and what each key does to the text.

import std/[options, strutils, unicode]
import ../sim/games
import controls, display, input_help, languages, page, page_parts

type Typing* = object
  ## Whether the player types a text now, and how far it is.
  isTyping*: bool
  lastLetter*: Option[char] ## none if there is no letter yet, or one that no key has

const
  fieldsArea = area(20, 80, 601, 341)
  field = fieldsArea.rows(5)[2] ## in the middle
  typedArea* = field
  promptArea = area(20, 184, 601, 24)
  noteBottom = promptArea.y - 8
  (noteWidth, noteLine, noteMargin) = (561, 18, 8)
  helpArea = area(20, 292, 601, 44)
  (cursorGap, cursorWidth, cursorHeight) = (3, 2, 22)
  cursorRoom = 2 * (cursorGap + cursorWidth) ## on both sides, so that the text is in the middle
  barWeights = [3, 1]
  giveUpTarget* = 1
  (emptyField*, emptyHelp*) = (1, 2)
    ## the numbers under which it is remembered how these parts look without a text

func isEnough(request: TextRequest; text: string): bool =
  ## Can this be the answer?
  not request.needsText or not text.isEmptyOrWhitespace

func write(page: var Page; text: string; help: TypingHelp) =
  ## Of a text that is too wide only the end is seen, where the player types. The original had no
  ## cursor there.
  let shown = page.lettering.endOf(text, larger, field.width - cursorRoom)
  page.writeCentered(field, [shown], style(larger, silver))
  if help == noHelp: return
  let x = field.x + (field.width + page.lettering.width(shown, larger)) div 2 + cursorGap
  let y = field.y + (field.height - cursorHeight) div 2
  for i in 0 ..< cursorWidth: page.addLine(x + i, y, x + i, y + cursorHeight - 1, softYellow)

func writeHelp(page: var Page; help: TypingHelp) =
  ## How to type with the device that the player uses.
  if help == noHelp: return
  let rows =
    if help.device != some(controllerDevice):
      @[tr"Type on the keyboard. <Enter> is Done, and <Escape> is Cancel."]
    else:
      @[tr"Up and down change the letter. Right adds one, and left takes it away.",
        tr("<{select}> adds a space. <{accept}> is Done, and <{back}> is Cancel.",
           select = help.controller.nameOf(selectButton), accept = help.controller.nameOf(
               lowerButton),
           back = help.controller.nameOf(rightHandButton))]
  for i, row in helpArea.rows(rows.len): page.writeCentered(row, [rows[i]], style(small, white))

func writeNote(page: var Page; note: string) =
  ## Above the prompt, where an on-screen keyboard does not hide it.
  let height = page.lettering.countRows(note, medium, noteWidth) * noteLine + 2 * noteMargin
  let box = area(field.x, noteBottom - height, field.width, height)
  page.addShade(box)
  page.addParagraphs(area(box.x + (box.width - noteWidth) div 2, box.y + noteMargin, noteWidth,
                          noteLine), note, style(medium, silver))

func addButtons(page: var Page; isEnough: bool) =
  ## `Done` is gray as long as the text is not enough.
  var done = doneButton
  if not isEnough: (done.color, done.background) = (gray, darkGray)
  let cancel = barButton(some(giveUpTarget), @[tr"Cancel"], large)
  page.addBar(bottomBar, [done, cancel], barWeights)
  page.back = some(giveUpTarget)

func typingPage*(lettering: Lettering; game: Game; request: TextRequest; help: TypingHelp): Page =
  ## The page before anything is typed.
  result = newPage(lettering)
  result.addTitle(request.title)
  result.addToday(game)
  if help == noHelp: result.addBar(bottomBar, [barButton(none(int), @[request.prompt], medium)])
  else:
    result.writeCentered(promptArea, [request.prompt], style(medium, white))
    if request.note != "": result.writeNote(request.note)
    result.keep(helpArea, emptyHelp)
    result.writeHelp(help)
    result.addButtons(request.isEnough(request.text))
  result.opening.takesPath = request.isPath
  result.addBox(field, glass)
  result.keep(field, emptyField)
  result.write(request.text, help)

func typedText*(lettering: Lettering; request: TextRequest; text: string; help: TypingHelp): Page =
  ## What is drawn anew when the text has changed.
  result = newPage(lettering)
  result.putBack(field, emptyField)
  result.write(text, help)
  if help != noHelp and request.needsText: result.addButtons(request.isEnough(text))

func changedHelp*(lettering: Lettering; help: TypingHelp): Page =
  ## What is drawn anew when the player uses another device.
  result = newPage(lettering)
  result.putBack(helpArea, emptyHelp)
  result.writeHelp(help)

func typingOf*(text: string): Typing =
  ## The player types, and has got so far.
  result.isTyping = true
  if text != "" and text[^1] <= '~': result.lastLetter = some(text[^1])

func press*(text: string; key: TypedKey; mostLetters: int): string =
  ## The text after a key.
  result = text
  case key.kind
  of addsLetter:
    if text.runeLen < mostLetters: result.add key.letter
  of takesLetter:
    if text != "": result.setLen(text.len - text.lastRune(text.high)[1])
  of accepts, givesUp, needsOtherHelp: discard

func ends*(key: TypedKey; text: string; request: TextRequest): bool =
  ## Is this the last key? A text that is not enough cannot be accepted.
  key.kind == givesUp or key.kind == accepts and request.isEnough(text)
