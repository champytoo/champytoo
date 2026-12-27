## The game's own fonts, from its files.

import std/options
import ../io/[fonts, game_files]
import lettering

type GameFonts* = array[TextSize, Font]

proc readGameFonts*(files: GameFiles): GameFonts =
  ## All of them, by size.
  for size, font in result.mpairs:
    let path = files.findPath("my" & $ord(size) & ".fnt")
    if path.isNone: raise newException(IOError, "a font is missing")
    font = readFile(path.get).readFont

func measure*(fonts: GameFonts): Lettering =
  ## How wide the letters are.
  for size, font in fonts:
    for letter, character in font.characters: result[size][letter] = character.width
