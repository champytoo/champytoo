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
  (left, right, bottom) = (20, 620, 420)
  top = 120
  topWithoutTitle = 80
  edge = 2
  margin = 10
  textWidth = 580
  rowHeight = 23
  answerWeights = [1, 3]

func textArea(letter: Letter): Area =
  ## The dimmed part of the page.
  let start = if letter.title == "": topWithoutTitle else: top
  area(left, start, right - left + 1, bottom - start + 1)

func addText(page: var Page; letter: Letter) =
  let area = letter.textArea
  page.addShade(area)
  if letter.isLine:
    page.writeCentered(area.inside(edge), [letter.text], style(larger, white))
  else:
    page.addParagraphs(area(area.x + margin, area.y + margin, textWidth, rowHeight), letter.text,
                       style(large, silver))

func addAnswers(page: var Page; answers: Answers) =
  ## The buttons at the bottom.
  case answers
  of pleaseWait:
    page.addBar(bottomBar, [barButton(none(int), @[tr"Please Wait"], medium, softYellow)])
  of readIt: page.addDone
  of yesOrNo:
    page.addBar(bottomBar, [barButton(some(yesTarget), @[tr"Yes"], large),
                            barButton(some(noTarget), @[tr"No"], large)], answerWeights)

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
  if letter.answers == yesOrNo:
    result.opening.start = some(if letter.expectsYes: yesTarget else: noTarget)
    result.back = some(noTarget)
