## The page with a message or with a question.

import std/options
import ../sim/[calendar, clubs]
import languages, page, page_parts

type
  Answers* = enum
    ## What the player can do with a message.
    pleaseWait ## nothing: it goes on by itself
    readIt
    yesOrNo
    yesNoOrBack ## where the player can also cancel what the question is about
  Letter* = object
    ## A message with all that is around it.
    heading*: string ## the name of a team, for example
    colors*: Colors ## of that
    weekday*: Weekday
    today*: Option[Date] ## none before the game has begun
    title*, text*: string
    isLine*: bool ## show the text as a single line in larger letters
    answers*: Answers
    expectsYes*: bool ## or else a question begins at the answer that changes nothing

const
  noTarget* = 0
  yesTarget* = 1
  answerWeights = [1, 3, 1]

func textArea(letter: Letter): Area =
  ## The dimmed part of the page.
  if letter.title == "": tallArea else: mainArea

func addText(page: var Page; letter: Letter) =
  let area = letter.textArea
  page.addShade(area)
  if letter.isLine:
    page.writeCentered(area.inside(listMargin), [letter.text], style(larger, white))
  else: page.addParagraphs(area.textRow, letter.text, style(large, silver))

func addAnswers(page: var Page; answers: Answers) =
  ## The buttons at the bottom.
  case answers
  of pleaseWait:
    page.addBar(bottomBar, [barButton(none(int), @[tr"Please Wait"], medium, softYellow)])
  of readIt: page.addDone
  of yesOrNo, yesNoOrBack:
    var buttons = @[barButton(some(yesTarget), @[tr"Yes"], large),
                    barButton(some(noTarget), @[tr"No"], large)]
    if answers == yesNoOrBack: buttons.add goBackButton(escapeTarget)
    page.addBar(bottomBar, buttons, answerWeights[0 .. buttons.high])

func addProgress*(page: var Page; part: float) =
  ## How much is done, from 0 to 1, in the place of `Please Wait`. The original has this bar while
  ## it makes a new game, but there it never gets further than four fifths of its length.
  const (sides, rim, depth) = (50, 7, 2)
  let (left, right) = (bottomBar.x + sides, bottomBar.x + bottomBar.width - sides)
  let (top, bottom) = (bottomBar.y + rim, bottomBar.y + bottomBar.height - rim)
  let (dark, light) = (gray.darken(depth), gray.lighten(depth))
  page.addBox(bottomBar, box(gray))
  page.addLine(left, top, left, bottom, dark)
  page.addLine(left, top, right, top, dark)
  page.addLine(right, top, right, bottom, light)
  page.addLine(left, bottom, right, bottom, light)
  let filled = int(part * float(right - left - 2))
  page.addFill(area(left + 1, top + 1, filled + 1, bottom - top - 1), darkGray)
  page.writeCentered(bottomBar, [$int(100 * part) & "%"], style(small, white).onBox(gray))

func isYes*(target: int): bool = target == yesTarget
  ## Whether the player has answered a question with yes.

func messagePage*(lettering: Lettering; photo: Photo; letter: Letter): Page =
  result = newPage(lettering, photo)
  result.addTitle(letter.heading, letter.colors)
  if letter.title != "": result.addSubtitle(letter.title)
  if letter.today.isSome: result.addDate(letter.weekday, letter.today.get)
  result.addText(letter)
  result.addAnswers(letter.answers)
  # Each message is a page of its own.
  if letter.answers in {yesOrNo, yesNoOrBack}:
    result.opening.start = some(if letter.expectsYes: yesTarget else: noTarget)
    result.back = some(if letter.answers == yesOrNo: noTarget else: escapeTarget)
