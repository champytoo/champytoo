## Windows bitmap fonts, the format of the game's `.FNT` files.

import bytes

type
  Pixel* = tuple[x, y: int]
  Character* = object
    width*: int
    pixels*: seq[Pixel] ## those that are set, from its top left corner
  Font* = object
    height*: int
    characters*: array[char, Character] ## without width where the font has none

const
  heightAt = 0x58
  firstCodeAt = 0x5F
  lastCodeAt = 0x60
  widthsAt = 0x76 ## for each character, its width and where its pixels are
  entrySize = 4
  columnWidth = 8 ## pixels are stored in columns, one byte for each row

func readPixels(data: string; start, width, height: int): seq[Pixel] =
  result = @[]
  for y in 0 ..< height:
    for x in 0 ..< width:
      let row = data.read(start + x div columnWidth * height + y, uint8)
      if (row and (0x80'u8 shr (x mod columnWidth))) != 0: result.add (x, y)

func readFont*(data: string): Font =
  ## The font in the contents of a file.
  result.height = int(data.read(heightAt, uint16))
  let first = data.read(firstCodeAt, uint8)
  for code in first .. data.read(lastCodeAt, uint8):
    let entry = widthsAt + entrySize * int(code - first)
    let width = int(data.read(entry, uint16))
    let pixelsAt = int(data.read(entry + 2, uint16))
    result.characters[char(code)] =
      Character(width: width, pixels: data.readPixels(pixelsAt, width, result.height))
