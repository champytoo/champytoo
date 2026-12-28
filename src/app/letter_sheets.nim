## Write in the game's own fonts, pixel for pixel, at the window's resolution.

import std/[tables, unicode]
import ../io/fonts
import ../ui/[areas, pictures]
import sdl, textures

type LetterSheet* = object
  ## All letters of a font, in rows.
  texture: Texture
  letters: Table[Rune, Area] ## where each is
  overhang, slantGap: int ## as in the font

const
  letterPixel = 0xFFFFFFFF'u32 ## white takes any color
  sheetWidth = 1024 ## All letters in one row would be too wide for some graphics cards.

proc newLetterSheet*(renderer: Renderer; font: Font): LetterSheet =
  result.slantGap = font.slantGap
  result.overhang = font.overhang
  let rowHeight = font.height + font.overhang
  var (x, y) = (0, 0)
  for letter, character in font.characters:
    if x + character.width > sheetWidth: (x, y) = (0, y + rowHeight)
    result.letters[letter] = area(x, y, character.width, rowHeight)
    x += character.width
  let height = y + rowHeight
  var pixels = newSeq[uint32](sheetWidth * height)
  for letter, character in font.characters:
    let place = result.letters[letter]
    for pixel in character.pixels:
      pixels[(place.y + font.overhang + pixel.y) * sheetWidth + place.x + pixel.x] = letterPixel
  result.texture = newTexture(renderer, sheetWidth, height)
  result.texture.fill(pixels, sheetWidth)
  ensure setTextureBlendMode(result.texture, BLENDMODE_BLEND)

proc write*(sheet: LetterSheet; renderer: Renderer; text: string; x, y, leastRoom: int;
            color: Color; scale: int) =
  ## Write a text of the game, with `scale` pixels for each of the original's. No letter takes less
  ## than `leastRoom`.
  ensure setTextureColorMod(sheet.texture, color.red, color.green, color.blue)
  var left = x
  for letter, gap in text.lettersWithGaps(sheet.slantGap):
    let place = sheet.letters.findLetter(letter)
    if place.width > 0:
      let source = place.toRect
      let target = area(left, y - sheet.overhang, place.width, place.height).toRect(scale)
      ensure renderTexture(renderer, sheet.texture, addr source, addr target)
    left += max(place.width, leastRoom) + gap
