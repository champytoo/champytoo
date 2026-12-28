## The fonts that the game is written in.
##
## Needs nothing of the original.

import std/[sequtils, tables, unicode]
import io/fonts
import ui/[game_fonts, lettering]
import suites

const
  westernLetters = toSeq(ord(' ') .. ord('~')).concat(toSeq(0xA0 .. 0xFF)).mapIt(Rune(it))
  otherLetters = ## some of those of other countries in Europe, and of Vietnam
    "€“”–ŠŽŸŒœĄąĆćĘęŁłŃńŚśŹźŻżČčĎďĚěŇňŘřŤťŮůŐőŰű" &
    "ĂăŞşŢţĞğİıĀāĒēĪīŪūĢģĶķĻļŅņĖėĮįŲųĐđ" &
    "ΑΒΓΔΘΛΞΠΣΦΨΩάβγδεζηθικλμξπρςστυφχψω" &
    "БГДЖЗИЙЛПФЦЧШЩЪЫЬЭЮЯбвгджзийклмнп" &
    "птфцчшщъыьэюяЄєІіЇїҐґЂђЉљЊњЋћЏџ" &
    "ƠơƯưẠạẤấẾếỘộỪừỶỷ"
  letters = westernLetters & otherLetters.toRunes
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
    check font.characters["A".runeAt(0)] == Character(width: 3, pixels: @[(0, 1), (0, 2), (1, 2)])
    check font.characters["€".runeAt(0)] == Character(width: 9, pixels: @[(0, 3), (8, 3)])
    check font.characters["Ω".runeAt(0)].width == 5
    check font.characters.len == 3

  test "shows a question mark for letters that it does not have":
    var font = smallFont.readBdf(baseline = 3)
    let mark = Character(width: 7)
    font.addMissing Font(characters: {"?".runeAt(0): mark, "A".runeAt(0): mark}.toTable)
    check font.characters.findLetter("語".runeAt(0)) == mark
    check font.characters.findLetter("A".runeAt(0)).width == 3

suite "the fonts of the program":
  let fonts = readGameFonts()

  test "have all letters, each within its width":
    for size, font in fonts:
      for letter in letters:
        let character = font.characters[letter]
        check character.width > 0
        for (x, y) in character.pixels:
          check x in 0 ..< character.width and y in -font.overhang ..< font.height
        check character.pixels.len > 0 or letter.isWhiteSpace

  test "leave a gap on both sides of letters with straight or round edges":
    for font in fonts:
      for letter in "BDGHIMNOQUbdehimnopqu".runes:
        let character = font.characters[letter]
        let columns = character.pixels.mapIt(int(it.x))
        check columns.min >= 1 or columns.max < character.width - 1

  test "have room for the accents above their capitals":
    const twoAccents = toRunes("ẤấẾếỘộỪừỶỷ")
    for font in fonts:
      for letter in letters:
        if letter in twoAccents: continue
        check font.characters[letter].pixels.allIt(it.y >= 0)

  test "have capitals of full size below the accents of S, Z and Y":
    func countRows(character: Character): int =
      let rows = character.pixels.mapIt(int(it.y))
      rows.max - rows.min + 1
    for size in [large, larger]:
      template characters: untyped = fonts[size].characters
      for (accented, plain) in {"Š": "S", "Ž": "Z", "Ÿ": "Y"}:
        # The accent and the gap below it take at least three rows.
        check characters[accented.runeAt(0)].countRows >= characters[plain.runeAt(0)].countRows + 3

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
      let digits = if size in {subtitle, title}: "023456789" else: "0123456789"
      for digit in digits.runes:
        check font.characters[digit].width == font.characters["0".runeAt(0)].width

  test "stand on the line that the pages expect":
    for size, font in fonts:
      check font.characters["H".runeAt(0)].pixels.mapIt(int(it.y)).max == size.baseline - 1

