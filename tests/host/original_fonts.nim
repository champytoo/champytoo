## The original's own fonts: Windows bitmap fonts, in its `.FNT` files. The port has others, so only
## tests that compare pages with those of the original need these.

import std/[options, tables, unicode]
import io/[bytes, fonts, game_files, texts]
import ui/game_fonts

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

func readFont(data: string): Font =
  ## The font in the contents of a file.
  result.height = int(data.read(heightAt, uint16))
  let first = data.read(firstCodeAt, uint8)
  for code in first .. data.read(lastCodeAt, uint8):
    let entry = widthsAt + entrySize * int(code - first)
    let width = int(data.read(entry, uint16))
    let pixelsAt = int(data.read(entry + 2, uint16))
    result.characters[($char(code)).decode.runeAt(0)] =
      Character(width: width, pixels: data.readPixels(pixelsAt, width, result.height))

proc readOriginalFonts*(files: GameFiles): GameFonts =
  ## All of them, by size, from a copy of the original.
  result = default(GameFonts)
  for size, font in result.mpairs:
    font = readFile(files.findPath("my" & $ord(size) & ".fnt").get).readFont
