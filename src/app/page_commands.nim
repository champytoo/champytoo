## What to paint for a page, as commands for a painter.

import ../io/texts
import ../ui/[areas, colors, draw_commands, page, pictures]

const
  dashes = [0xF0F0'u16, 0x0F0F] ## the second ones are where the first ones have gaps
  heldPlace = 1000 ## where it is kept how a button looks while it is held; pages have lower numbers

func line(x, y, toX, toY: int; color: PaletteColor; pattern = wholeLine): DrawCommand =
  DrawCommand(kind: lineCommand, x: x, y: y, toX: toX, toY: toY, color: uint8(color),
              pattern: pattern)

func toCommand*(stroke: Stroke; pitch: PixelPicture): DrawCommand =
  ## One thing to draw on the page.
  case stroke.kind
  of fillStroke: DrawCommand(kind: fillCommand, box: stroke.area, color: uint8(stroke.color))
  of shadeStroke: DrawCommand(kind: shadeCommand, box: stroke.area, color: shadeStep)
  of lineStroke:
    line(stroke.x, stroke.y, stroke.toX, stroke.toY, stroke.color,
         if stroke.isDashed: dashes[0] else: wholeLine)
  of textStroke:
    DrawCommand(kind: textCommand, textX: stroke.textX, textY: stroke.textY,
                text: stroke.text.encode, size: stroke.size, leastRoom: stroke.leastRoom,
                color: uint8(stroke.color))
  of pictureStroke:
    case stroke.picture
    of pitchPicture:
      var picture = pitch
      (picture.area.x, picture.area.y) = (stroke.pictureX, stroke.pictureY)
      DrawCommand(kind: pictureCommand, picture: picture, isPhoto: true)
  of keepStroke: DrawCommand(kind: keepCommand, part: stroke.part, place: stroke.number)
  of putBackStroke: DrawCommand(kind: putBackCommand, part: stroke.part, place: stroke.number)

func pressCommands*(area: Area; box: BoxColor): seq[DrawCommand] =
  ## Let a button look pressed: what is on it moves to the lower right, and the light comes from
  ## there. How it looked is kept for `releaseCommands`.
  let (left, top) = (area.x + 1, area.y + 1)
  let (right, bottom) = (area.x + area.width - 1, area.y + area.height - 2)
  let color = if box.isGlass: glassEdges else: box.color
  let shadow = color.darken(2)
  let face = area(left, top, right - left - 1, bottom - top - 1)
  result.add DrawCommand(kind: keepCommand, part: area, place: heldPlace)
  for (x, y, toX, toY) in [(left, bottom, left, top), (left, top, right, top),
                           (right, top, right, bottom), (right, bottom, left, bottom),
                           (right - 1, top + 1, right - 1, bottom - 1),
                           (right - 1, bottom - 1, left + 1, bottom - 1)]:
    result.add line(x, y, toX, toY, color)
  result.add DrawCommand(kind: keepCommand, part: face, place: heldPlace + 1)
  result.add DrawCommand(kind: putBackCommand, place: heldPlace + 1,
                         part: area(face.x + 2, face.y + 2, face.width, face.height))
  for (x, y, toX, toY) in [(left, bottom, left, top), (left, top, right, top),
                           (left + 1, bottom - 1, left + 1, top + 1),
                           (left + 1, top + 1, right - 1, top + 1)]:
    result.add line(x, y, toX, toY, shadow)

func releaseCommand*(area: Area): DrawCommand =
  ## Let a button look as before it was pressed.
  DrawCommand(kind: putBackCommand, part: area, place: heldPlace)

func outline*(area: Area; isOdd: bool): seq[DrawCommand] =
  ## The dashed edge of what is dragged, on the screen and not on the page. It moves like ants.
  let (left, top) = (max(area.x, 0), max(area.y, 0))
  let right = min(left + area.width, pictureWidth) - 1
  let bottom = min(top + area.height, pictureHeight) - 1
  result = @[]
  for (x, y, toX, toY) in [(left, top, left, bottom), (left, bottom, right, bottom),
                           (right, bottom, right, top), (right, top, left, top)]:
    result.add line(x, y, toX, toY, paleGray, dashes[ord(isOdd)])
    result[^1].canvas = shownScreen
