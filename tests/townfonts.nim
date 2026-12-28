## The fonts that the game is written in.
##
## Needs nothing of the original.

import std/[sequtils, strutils]
import io/fonts
import ui/[game_fonts, lettering]
import suites

const
  letters = {' ' .. '~', '\xA0' .. '\xFF'} ## of Western Europe
  moreRoom = 20 ## rows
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

  test "leave a gap on both sides of letters with straight or round edges":
    for font in fonts:
      for letter in "BDGHIMNOQUbdehimnopqu":
        let character = font.characters[letter]
        let columns = character.pixels.mapIt(int(it.x))
        check columns.min >= 1 or columns.max < character.width - 1

  test "have room for the accents above their capitals":
    # The program cuts off what is higher than a row of text. With more room it would cut nothing.
    for size, font in fonts:
      let roomy = readFile("assets/fonts/" & $size & ".bdf").readBdf(size.baseline + moreRoom)
      for letter in letters:
        check font.characters[letter].pixels.len == roomy.characters[letter].pixels.len

  test "have capitals of full size below the accents of S, Z and Y":
    func countRows(character: Character): int =
      let rows = character.pixels.mapIt(int(it.y))
      rows.max - rows.min + 1
    for size in [large, larger]:
      template characters: untyped = fonts[size].characters
      for (accented, plain) in {'\x8A': 'S', '\x8E': 'Z', '\x9F': 'Y'}:
        # The accent and the gap below it take at least three rows.
        check characters[accented].countRows >= characters[plain].countRows + 3

  test "keep letters apart whose slanted strokes would touch":
    let lettering = fonts.measure
    func gapIn(lettering: Lettering; text: string; size: TextSize): int =
      result = lettering.width(text, size)
      for letter in text: result -= lettering.width($letter, size)
    for size in [small, medium, large, larger]:
      check lettering.gapIn("Haywood", size) == 1
      check lettering.gapIn("Harvey", size) == 1
      check lettering.gapIn("Every", size) == 1
      check lettering.gapIn("Dave Watson", size) == 0
    check lettering.gapIn("Haywood", title) == 0

  test "have digits of one width, for tables":
    for size, font in fonts:
      # Headings have no tables, and look better with a narrow "1".
      let digits = if size in {subtitle, title}: Digits - {'1'} else: Digits
      for digit in digits: check font.characters[digit].width == font.characters['0'].width

  test "stand on the line that the pages expect":
    for size, font in fonts:
      check font.characters['H'].pixels.mapIt(int(it.y)).max == size.baseline - 1

