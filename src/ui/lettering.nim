## The fonts of the game, the sizes of letters, and how much room texts take.

import std/[sequtils, strutils, tables, unicode]
import ../io/fonts
import languages

# --- Lettering ---
# The sizes of letters, and how much room texts take.

type
  TextSize* = enum
    ## The game's fonts, from the smallest; the value is the number in the name of the file.
    tiny = 1, small = 2, medium = 3, large = 4, larger = 5, subtitle = 6, title = 7
  LetterRoom = object
    ## How much room the letters of a font take.
    widths*: Table[Rune, int]
    slantGap*: int ## between two that would touch
  Lettering* = ref array[TextSize, LetterRoom] ## nobody changes it any more
  SizeRules = object
    rise: int ## the room above the capitals
    height: int ## of the capitals
    gap: int ## between two rows
    shadow: int ## how far that falls

const sizes: array[TextSize, SizeRules] = [
  tiny: SizeRules(rise: 2, height: 9, gap: 2, shadow: 2),
  small: SizeRules(rise: 3, height: 10, gap: 2, shadow: 2),
  medium: SizeRules(rise: 4, height: 12, gap: 2, shadow: 2),
  large: SizeRules(rise: 5, height: 14, gap: 3, shadow: 2),
  larger: SizeRules(rise: 6, height: 17, gap: 4, shadow: 2),
  subtitle: SizeRules(rise: 9, height: 17, gap: 4, shadow: 4),
  title: SizeRules(rise: 9, height: 17, gap: 4, shadow: 4)]

func width*(lettering: Lettering; text: string; size: TextSize; leastRoom = 0): int =
  ## How wide a text is, if no letter takes less than some room.
  result = 0
  for letter, gap in text.lettersWithGaps(lettering[size].slantGap):
    result += max(lettering[size].widths.findLetter(letter), leastRoom) + gap

func shorten*(lettering: Lettering; text: string; size: TextSize; width: int;
              leastRoom = 0): string =
  ## The text, or if it is too wide as much of it as fits before a full stop.
  result = text
  while lettering.width(result, size, leastRoom) > width:
    if result.endsWith("."): result.setLen(result.len - 1)
    let (_, last) = result.lastRune(result.high)
    result.setLen(result.len - last)
    result.add '.'

func fittingSize*(lettering: Lettering; texts: openArray[string]; size: TextSize; width: int;
                  leastRoom = 0): TextSize =
  ## The size for texts that belong together. Pages have room for the English words, so those of
  ## another language can be too long, and then the letters are smaller.
  result = size
  if not isTranslated(): return
  while result > low(TextSize) and
      texts.anyIt(lettering.width(it, result, leastRoom) > width): dec result

func endOf*(lettering: Lettering; text: string; size: TextSize; width: int): string =
  ## A text, or if it is too wide as much of its end as there is room for behind three dots.
  result = text
  var start = 0
  while lettering.width(result, size) > width:
    start += text.runeLenAt(start)
    result = "..." & text[start .. ^1]

func shadow*(size: TextSize): int = sizes[size].shadow
  ## How far below and to the right of a text its shadow is.

func baseline*(size: TextSize): int = sizes[size].rise + sizes[size].height
  ## How far below the top of a letter's row the line is that it stands on.

func riseTo*(size: TextSize; y: int): int = y - sizes[size].rise
  ## Where to write so that the capitals begin at `y`.

func rowStart*(size: TextSize; y, height, row, count: int): int =
  ## Where to write one of `count` rows, counted from 0, that are centered together in a stretch.
  let rules = sizes[size]
  let needed = count * rules.height + (count - 1) * rules.gap
  y - rules.rise + (height - needed) div 2 + row * (rules.height + rules.gap)

# --- Game fonts ---
# The fonts that the game is written in. `docs/ASSETS.md` says where they come from.

type GameFonts* = array[TextSize, Font]

func readSource(name: string): string {.compileTime.} =
  staticRead("../../assets/fonts/" & name & ".bdf")

const
  sources: array[TextSize, string] = [
    tiny: readSource("tiny"), small: readSource("small"), medium: readSource("medium"),
    large: readSource("large"), larger: readSource("larger"), subtitle: readSource("subtitle"),
    title: readSource("title")]
  moreSources: array[TextSize, string] = [
    tiny: readSource("tiny-more"), small: readSource("small-more"),
    medium: readSource("medium-more"), large: readSource("large-more"),
    larger: readSource("larger-more"), subtitle: readSource("subtitle-more"),
    title: readSource("title-more")]
    ## The letters of more languages, which the others do not have.

func readGameFonts*(): GameFonts =
  ## All of them, by size.
  result = default(GameFonts)
  for size, font in result.mpairs:
    font = sources[size].readBdf(size.baseline)
    font.addMissing moreSources[size].readBdf(size.baseline)
    # In the other sizes no strokes touch.
    if size in small .. larger: font.slantGap = 1

func measure*(fonts: GameFonts): Lettering =
  ## How wide the letters are.
  result = new Lettering
  for size, font in fonts:
    result[size].slantGap = font.slantGap
    for letter, character in font.characters: result[size].widths[letter] = character.width
