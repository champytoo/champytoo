## Pictures in 256 colors: their palettes, the photos of grounds, and a pitch of the program's own.

import std/[strutils, unicode]
import ../sim/clubs
import areas, colors

# --- Pictures ---
# Pictures in 256 colors, as the game has them.

const
  pictureWidth* = 640 ## of a whole page
  pictureHeight* = 480

type
  Color* = object
    red*, green*, blue*: uint8
  Palette* = array[256, Color]
  Picture* = array[pictureWidth * pictureHeight, uint8] ## the palette index of each pixel
  PixelPicture* = object
    ## A picture of any size whose pixels are places in the palette.
    area*: Area ## where it goes
    pixels*: string

const wholePage* = area(0, 0, pictureWidth, pictureHeight)

# --- Ground photos ---
# The photos of the grounds of clubs, which have the names of the clubs in short.

const mostLetters = 8 ## of a file's name

func groundPhotos*(club: Club): array[2, string] =
  ## What the photo of a club's ground may be called. The first one that there is counts.
  func file(name: string): string =
    let short = name.replace('.', '_')
    short.runeSubStr(0, min(short.runeLen, mostLetters)) & ".pcx"
  [file(club.englishShortName.replace(' ', '_')), file(club.englishShortName.replace(" ", ""))]

# --- Palettes ---
# Which colors the places of the palette stand for.
#
# The first ones belong to the photo behind a page, and once more, darker, to its dim parts. From
# 128 on they are the same on every page; `colors.nim` has their names.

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

func paletteOf*(photo: string): Palette =
  ## The colors of a page on a photo with these: red, green and blue of each of its places.
  result = commonPalette()
  for place in 0 ..< photoColors:
    let color = fade((int(photo[3 * place]), int(photo[3 * place + 1]),
                      int(photo[3 * place + 2])))
    result[place] = color.toShown
    result[photoColors + place] = color.scale(3, 5).toShown

# --- Plain pitch ---
# A pitch of the program's own, for behind the tactics where the game's files have no picture of
# one.

const
  (width, height) = (303, 429) ## as large as the one of the original
  (middle, halfway) = (width div 2, height div 2)
  edge = 8 ## between the picture's edge and the lines
  (grass, chalk) = (char(darkGreen), char(darkGreen - 1))
  (areaWidth, areaDepth) = (170, 68)
  (smallWidth, smallDepth) = (78, 24)
  spotDepth = 45 ## of the penalty spot
  radius = 38 ## of all circles

func isOnCircle(x, y, centerY: int): bool =
  let square = (x - middle) * (x - middle) + (y - centerY) * (y - centerY)
  square in radius * radius - radius .. radius * radius + radius

func isOnBox(x, depth, boxWidth, boxDepth: int): bool =
  ## Is it on one of the three lines before a goal? The depth is counted from the goal line.
  let aside = abs(x - middle)
  aside == boxWidth div 2 and depth <= boxDepth or depth == boxDepth and aside <= boxWidth div 2

func isChalk(x, y: int): bool =
  if x notin edge ..< width - edge or y notin edge ..< height - edge: return false
  let depth = min(y, height - 1 - y) - edge ## from the nearer goal line
  x in [edge, width - 1 - edge] or depth == 0 or y == halfway or
    isOnBox(x, depth, areaWidth, areaDepth) or isOnBox(x, depth, smallWidth, smallDepth) or
    isOnCircle(x, y, halfway) or depth > areaDepth and isOnCircle(x, depth, spotDepth)

func drawPitch*(): PixelPicture =
  ## The picture, for the upper left corner of the page.
  var pixels = grass.repeat(width * height)
  for y in 0 ..< height:
    for x in 0 ..< width:
      if isChalk(x, y): pixels[y * width + x] = chalk
  PixelPicture(area: area(0, 0, width, height), pixels: pixels)
