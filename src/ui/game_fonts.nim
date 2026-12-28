## The fonts that the game is written in: those of the player's copy, and one of the program's own
## for each that is missing there. `docs/ASSETS.md` says where these come from.

import std/options
import ../io/[bdf_fonts, fonts, game_files]
import lettering

type GameFonts* = array[TextSize, Font]

const
  ownFolder = "../../assets/fonts/"
  ownFonts: array[TextSize, string] = [
    tiny: staticRead(ownFolder & "tiny.bdf"), small: staticRead(ownFolder & "small.bdf"),
    medium: staticRead(ownFolder & "medium.bdf"), large: staticRead(ownFolder & "helvR14.bdf"),
    larger: staticRead(ownFolder & "helvR18.bdf"), subtitle: staticRead(ownFolder & "helvB18.bdf"),
    title: staticRead(ownFolder & "helvB18.bdf")]

proc readGameFonts*(files: GameFiles): GameFonts =
  ## All of them, by size.
  result = default(GameFonts)
  for size, font in result.mpairs:
    let path = files.findPath("my" & $ord(size) & ".fnt")
    font = if path.isSome: readFile(path.get).readFont
           else: ownFonts[size].readBdf(size.baseline)

func measure*(fonts: GameFonts): Lettering =
  ## How wide the letters are.
  result = default(Lettering)
  for size, font in fonts:
    for letter, character in font.characters: result[size][letter] = character.width
