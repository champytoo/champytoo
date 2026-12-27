## Which colors the places of the palette stand for.
##
## The first ones belong to the photo behind a page, and once more, darker, to its dim parts. From
## 128 on they are the same on every page; `colors.nim` has their names.

import colors, pictures

type FullColor = tuple[red, green, blue: int]

const
  photoColors = 64
  middleColors: array[10, FullColor] = [
    (165, 0, 0), (255, 87, 0), (255, 209, 30), (0, 128, 0), (0, 38, 168), (107, 0, 162),
    (101, 101, 101), (0, 177, 177), (0, 90, 90), (80, 0, 29)] ## of the groups from `paleRed` on
  shades = [150, 125, 100, 75, 50] ## percent of the middle one, from the lightest

func toShown(color: FullColor): Color =
  ## The game's screen had 64 levels of each part of a color.
  func level(value: int): uint8 = uint8(min(value, 255) div 4 * 255 div 63)
  Color(red: level(color.red), green: level(color.green), blue: level(color.blue))

func scale(color: FullColor; numerator, denominator: int): FullColor =
  (color.red * numerator div denominator, color.green * numerator div denominator,
   color.blue * numerator div denominator)

func commonPalette(): Palette =
  ## The colors that are the same on every page.
  result[black] = toShown((0, 0, 0))
  result[white] = toShown((255, 255, 255))
  result[silver] = toShown((200, 200, 200))
  for group, middle in middleColors:
    for shade, percent in shades:
      result[paleRed + group * shades.len + shade] = middle.scale(percent, 100).toShown

func fade(color: FullColor): FullColor =
  ## Photos have less contrast than their files, so that a page on them can be read.
  func level(value: int): int = value * 31 div 63 + 16
  (color.red.level, color.green.level, color.blue.level)

func paletteOf*(photo: string; isFaded = true): Palette =
  ## The colors of a page on a photo with these: red, green and blue of each of its places.
  result = commonPalette()
  for place in 0 ..< photoColors:
    var color: FullColor = (int(photo[3 * place]), int(photo[3 * place + 1]),
                            int(photo[3 * place + 2]))
    if isFaded: color = color.fade
    result[place] = color.toShown
    result[photoColors + place] = color.scale(3, 5).toShown
