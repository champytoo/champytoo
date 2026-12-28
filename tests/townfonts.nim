## The fonts that the game is written in.
##
## Needs nothing of the original.

import std/[sequtils, strutils]
import io/fonts
import ui/[game_fonts, lettering]
import suites

const
  letters = {' ' .. '~', '\xA0' .. '\xFF'} ## of Western Europe
  smallFont = """STARTFONT 2.1
STARTCHAR A
ENCODING 65
DWIDTH 3 0
BBX 2 2 -1 0
BITMAP
80
C0
ENDCHAR
STARTCHAR Euro
ENCODING 8364
DWIDTH 9 0
BBX 9 1 0 -1
BITMAP
8080
ENDCHAR
STARTCHAR Omega
ENCODING 937
DWIDTH 5 0
BBX 1 1 0 0
BITMAP
80
ENDCHAR
ENDFONT
"""

suite "a font in the format BDF":
  test "has its letters where the game looks for them":
    let font = smallFont.readBdf(baseline = 3)
    check font.height == 4
    check font.characters['A'] == Character(width: 3, pixels: @[(0, 1), (0, 2), (1, 2)])
    check font.characters['\x80'] == Character(width: 9, pixels: @[(0, 3), (8, 3)])
    check font.characters.countIt(it.width > 0) == 2

suite "the fonts of the program":
  let fonts = readGameFonts()

  test "have all letters, each within its width":
    for size, font in fonts:
      for letter in letters:
        let character = font.characters[letter]
        check character.width > 0
        check character.pixels.allIt(it.x in 0 ..< character.width and it.y in 0 ..< font.height)
        check character.pixels.len > 0 or letter in {' ', '\xA0'}

  test "leave a gap between the letters of names, as the rows of a squad show many":
    for size in [large, larger]:
      for letter in Letters + Digits:
        let character = fonts[size].characters[letter]
        check character.pixels.mapIt(int(it.x)).max < character.width - 1

  test "stand on the line that the pages expect":
    for size, font in fonts:
      check font.characters['H'].pixels.mapIt(int(it.y)).max == size.baseline - 1

