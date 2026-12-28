## Fonts of fixed pixels, in the plain format BDF. Their letters are found by their numbers in
## Unicode; the game's texts have one byte for each letter.

import std/strutils

type
  Pixel* = tuple[x, y: int]
  Character* = object
    width*: int
    pixels*: seq[Pixel] ## those that are set, from its top left corner
  Font* = object
    height*: int
    slantGap*: int ## more room between two letters whose slanted strokes would touch
    characters*: array[char, Character] ## without width where the font has none
  Box = object
    ## Where the pixels of a letter are: from its start, and up from the line that it stands on.
    width, height, left, bottom: int

const specialLetters = [
    0x20AC, 0, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, 0x02C6, 0x2030, 0x0160, 0x2039,
    0x0152, 0, 0x017D, 0, 0, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014, 0x02DC,
    0x2122, 0x0161, 0x203A, 0x0153, 0, 0x017E, 0x0178]
  ## What the bytes from 128 on stand for in Windows' fonts. All other bytes are as in Unicode.

func gapAfter*(text: string; place, slantGap: int): int =
  ## How much room there is between a letter of a text and the next one, beside that of the letter.
  const (leaning, slanted) = ({'k', 'r', 'v' .. 'z'}, {'v' .. 'z'})
  if place < text.high and text[place] in leaning and text[place + 1] in slanted: slantGap else: 0

func toByte(number: int): int =
  ## Which byte stands for a letter; below 0 for none.
  if number in 0 .. 127 or number in 160 .. 255: number
  elif number == 0 or number notin specialLetters: -1
  else: 128 + specialLetters.find(number)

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
    if top + row < 0: continue
    for column in 0 ..< box.width:
      let bits = fromHex[int]($digits[column div 4])
      if (bits and (8 shr (column mod 4))) != 0: result.pixels.add (left + column, top + row)

func readBdf*(data: string; baseline: int): Font =
  ## The font in the contents of a file. Its letters stand on the bottom of row `baseline - 1`.
  result = default(Font)
  var number, advance: int
  var box: Box
  var rows: seq[string]
  var isInPixels = false
  for line in data.splitLines:
    let values = line.splitWhitespace
    if values.len == 0: continue
    case values[0]
    of "ENCODING": number = values[1].parseInt.toByte
    of "DWIDTH": advance = values[1].parseInt
    of "BBX": box = values.readBox
    of "BITMAP":
      isInPixels = true
      rows = @[]
    of "ENDCHAR":
      isInPixels = false
      if number < 0: continue
      result.characters[char(number)] = rows.toCharacter(box, advance, baseline)
      result.height = max(result.height, baseline - box.bottom)
    elif isInPixels: rows.add values[0]
