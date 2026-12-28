## The fonts that the game is written in. `docs/ASSETS.md` says where they come from.

import ../io/fonts
import lettering

type GameFonts* = array[TextSize, Font]

const
  folder = "../../assets/fonts/"
  sources: array[TextSize, string] = [
    tiny: staticRead(folder & "tiny.bdf"), small: staticRead(folder & "small.bdf"),
    medium: staticRead(folder & "medium.bdf"), large: staticRead(folder & "large.bdf"),
    larger: staticRead(folder & "larger.bdf"), subtitle: staticRead(folder & "subtitle.bdf"),
    title: staticRead(folder & "title.bdf")]

func readGameFonts*(): GameFonts =
  ## All of them, by size.
  result = default(GameFonts)
  for size, font in result.mpairs:
    font = sources[size].readBdf(size.baseline)
    # In the other sizes no strokes touch.
    if size in small .. larger: font.slantGap = 1

func measure*(fonts: GameFonts): Lettering =
  ## How wide the letters are.
  result = default(Lettering)
  for size, font in fonts:
    result[size].slantGap = font.slantGap
    for letter, character in font.characters: result[size].widths[letter] = character.width
