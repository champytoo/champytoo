## Write in the game's own fonts, pixel for pixel, at the window's resolution.

import ../io/fonts
import ../ui/[areas, pictures]
import sdl, textures

type LetterSheet* = object
  ## All letters of a font side by side.
  texture: Texture
  letters: array[char, Area] ## where each is; without width where the font has none

const letterPixel = 0xFFFFFFFF'u32 ## white takes any color

proc newLetterSheet*(renderer: Renderer; font: Font): LetterSheet =
  var width = 0
  for letter, character in font.characters:
    result.letters[letter] = area(width, 0, character.width, font.height)
    width += character.width
  var pixels = newSeq[uint32](width * font.height)
  for letter, character in font.characters:
    for (x, y) in character.pixels:
      pixels[y * width + result.letters[letter].x + x] = letterPixel
  result.texture = newTexture(renderer, width, font.height)
  result.texture.fill(pixels, width)
  ensure setTextureBlendMode(result.texture, BLENDMODE_BLEND)

func isOpen*(sheet: LetterSheet): bool = sheet.texture != nil

proc close*(sheet: LetterSheet) = destroyTexture(sheet.texture)

proc write*(sheet: LetterSheet; renderer: Renderer; text: string; x, y, leastRoom: int;
            color: Color; scale: int) =
  ## Write a text of the game, with `scale` pixels for each of the original's. No letter takes less
  ## than `leastRoom`.
  ensure setTextureColorMod(sheet.texture, color.red, color.green, color.blue)
  var left = x
  for letter in text:
    let place = sheet.letters[letter]
    if place.width > 0:
      let source = place.toRect
      let target = area(left, y, place.width, place.height).toRect(scale)
      ensure renderTexture(renderer, sheet.texture, addr source, addr target)
    left += max(place.width, leastRoom)
