## A pitch of the program's own, for behind the tactics where the game's files have no picture of
## one.

import std/strutils
import areas, colors, pictures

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
