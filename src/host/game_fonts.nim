## The game's own fonts, from its disk.

import std/options
import ../io/fonts
import ../ui/lettering
import disk

type GameFonts* = array[TextSize, Font]

proc readGameFonts*(disk: Disk): GameFonts =
  ## All of them, by size.
  for size, font in result.mpairs:
    let path = disk.findPath("my" & $ord(size) & ".fnt")
    if path.isNone: raise newException(IOError, "a font is missing")
    font = readFile(path.get).readFont
