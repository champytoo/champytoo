## Fonts of fixed pixels, in the plain format BDF.

import std/[hashes, strutils, tables]
from std/unicode import Rune, fastRuneAt, `==`

type
  Pixel* = tuple[x, y: int8] ## as there are many
  Character* = object
    width*: int
    pixels*: seq[Pixel] ## those that are set, from its top left corner; `y` can be below 0
  Font* = object
    height*: int
    overhang*: int ## how many rows some capitals with two accents reach above the others
    slantGap*: int ## more room between two letters whose slanted strokes would touch
    characters*: Table[Rune, Character]
  Box = object
    ## Where the pixels of a letter are: from its start, and up from the line that it stands on.
    width, height, left, bottom: int

const unknownLetter = Rune('?') ## stands for each letter that a font does not have

func hash*(letter: Rune): Hash = hash(int32(letter))

iterator lettersWithGaps*(text: string; slantGap: int): tuple[letter: Rune; gap: int] =
  ## The letters of a text, and how much room there is between each and the next one, beside that of
  ## the letter.
  const (leaning, slanted) = ({'k', 'r', 'v' .. 'z'}, {'v' .. 'z'})
  var place = 0
  while place < text.len:
    let isLeaning = text[place] in leaning
    var letter: Rune
    fastRuneAt(text, place, letter)
    let wouldTouch = isLeaning and place < text.len and text[place] in slanted
    yield (letter, if wouldTouch: slantGap else: 0)

func findLetter*[T](letters: Table[Rune, T]; letter: Rune): T =
  ## What there is for a letter, or for a question mark if the font does not have it.
  if letter in letters: letters[letter] else: letters.getOrDefault(unknownLetter)

func readBox(values: seq[string]): Box =
  Box(width: values[1].parseInt, height: values[2].parseInt, left: values[3].parseInt,
      bottom: values[4].parseInt)

func toCharacter(rows: seq[string]; box: Box; advance, baseline: int): Character =
  ## A letter whose pixels all are within its width: some lean over its edges in the file.
  let width = max(advance, box.width)
  let left = clamp(box.left, 0, width - box.width)
  let top = baseline - box.bottom - box.height
  result = Character(width: width)
  for row, digits in rows:
    for column in 0 ..< box.width: # A digit has four pixels, the left one in its highest bit.
      let bits = fromHex[int]($digits[column div 4])
      if (bits and (8 shr (column mod 4))) != 0:
        result.pixels.add (int8(left + column), int8(top + row))

func readBdf*(data: string; baseline: int): Font =
  ## The font in the contents of a file. Its letters stand on the bottom of row `baseline - 1`.
  result = default(Font)
  var letter: Rune
  var advance: int
  var box: Box
  var rows: seq[string]
  var isInPixels = false
  for line in data.splitLines:
    let values = line.splitWhitespace
    if values.len == 0: continue
    case values[0]
    of "ENCODING": letter = Rune(values[1].parseInt)
    of "DWIDTH": advance = values[1].parseInt
    of "BBX": box = values.readBox
    of "BITMAP":
      isInPixels = true
      rows = @[]
    of "ENDCHAR":
      isInPixels = false
      result.characters[letter] = rows.toCharacter(box, advance, baseline)
      result.height = max(result.height, baseline - box.bottom)
      result.overhang = max(result.overhang, box.bottom + box.height - baseline)
    elif isInPixels: rows.add values[0]

func addMissing*(font: var Font; other: Font) =
  ## Take the letters that a font lacks from another one.
  for letter, character in other.characters:
    if letter notin font.characters: font.characters[letter] = character
  font.height = max(font.height, other.height)
  font.overhang = max(font.overhang, other.overhang)
