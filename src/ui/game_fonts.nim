## The fonts that the game is written in. `docs/ASSETS.md` says where they come from.

import std/[tables, unicode]
import ../io/fonts
import lettering

type GameFonts* = array[TextSize, Font]

func readSource(name: string): string {.compileTime.} =
  staticRead("../../assets/fonts/" & name & ".bdf")

const
  sources: array[TextSize, string] = [
    tiny: readSource("tiny"), small: readSource("small"), medium: readSource("medium"),
    large: readSource("large"), larger: readSource("larger"), subtitle: readSource("subtitle"),
    title: readSource("title")]
  moreSources: array[TextSize, string] = [
    tiny: readSource("tiny-more"), small: readSource("small-more"),
    medium: readSource("medium-more"), large: readSource("large-more"),
    larger: readSource("larger-more"), subtitle: readSource("subtitle-more"),
    title: readSource("title-more")]
    ## The letters of more languages, which the others do not have.

func readGameFonts*(): GameFonts =
  ## All of them, by size.
  result = default(GameFonts)
  for size, font in result.mpairs:
    font = sources[size].readBdf(size.baseline)
    font.addMissing moreSources[size].readBdf(size.baseline)
    # In the other sizes no strokes touch.
    if size in small .. larger: font.slantGap = 1

func measure*(fonts: GameFonts): Lettering =
  ## How wide the letters are.
  result = new Lettering
  for size, font in fonts:
    result[size].slantGap = font.slantGap
    for letter, character in font.characters: result[size].widths[letter] = character.width
