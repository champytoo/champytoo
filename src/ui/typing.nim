## A page to type a text, and what each key does to the text.

import std/[options, unicode]
import ../sim/games
import display, page, page_parts

type Typing* = object
  ## Whether the player types a text now, and how far it is.
  isTyping*: bool
  lastLetter*: Option[char] ## none if there is no letter yet, or one that no key has

const
  fieldsArea = area(20, 80, 601, 341)
  field = fieldsArea.rows(5)[2] ## in the middle
  emptyField* = 1 ## the number under which it is remembered how the field looks without a text

func write(page: var Page; text: string) =
  ## Of a text that is too wide only the end is seen, where the player types.
  page.writeCentered(field, [page.lettering.endOf(text, larger, field.width)],
                     style(larger, silver))

func typingPage*(lettering: Lettering; game: Game; request: TextRequest): Page =
  ## The page before anything is typed.
  result = newPage(lettering)
  result.addTitle(request.title)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  result.addBar(bottomBar, [barButton(none(int), @[request.prompt], medium)])
  result.addBox(field, glass)
  result.keep(field, emptyField)
  result.write(request.text)

func typedText*(lettering: Lettering; text: string): Page =
  ## What is drawn anew when the text has changed.
  result = newPage(lettering)
  result.putBack(field, emptyField)
  result.write(text)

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
  of accepts, givesUp: discard
