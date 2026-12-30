## Carry out the commands of `ui/draw_commands.nim` pixel by pixel, which gives exactly the picture
## that the original draws.

import std/tables
import ../io/fonts
import ../ui/[areas, draw_commands, lettering, pictures]

type PixelCanvas* = ref object
  pictures*: array[Canvas, ref Picture]
  palette*: Palette
  kept: Table[int, string]
  fonts: GameFonts

const patternSize = 16

proc newPixelCanvas*(fonts: GameFonts): PixelCanvas =
  ## A canvas with nothing on it.
  result = PixelCanvas(fonts: fonts)
  for picture in result.pictures.mitems: new picture

proc put(picture: ref Picture; x, y: int; color: uint8) =
  ## Set one pixel. What is beyond the right edge comes out at the left of the next row, as in the
  ## original, whose lines sometimes are that long.
  let place = y * pictureWidth + x
  if place in 0 ..< picture[].len: picture[place] = color

func colorAt(picture: ref Picture; x, y: int): uint8 =
  ## The color of a pixel, which is beyond the right edge as above.
  let place = y * pictureWidth + x
  if place in 0 ..< picture[].len: picture[place] else: 0

proc paintBox(canvas: PixelCanvas; command: DrawCommand) =
  let (box, picture) = (command.box, canvas.pictures[command.canvas])
  for y in box.y ..< box.y + box.height:
    for x in box.x ..< box.x + box.width:
      picture.put(x, y, if command.kind == fillCommand: command.color
                        else: picture.colorAt(x, y) xor command.color)

proc paintStraight(canvas: PixelCanvas; line: DrawCommand) =
  ## A line along a row or a column, with gaps where its pattern has them.
  let isAcross = line.y == line.toY
  let ends = if isAcross: (line.x, line.toX) else: (line.y, line.toY)
  for at in min(ends[0], ends[1]) .. max(ends[0], ends[1]):
    if (line.pattern and (1'u16 shl (at and (patternSize - 1)))) == 0: continue
    if isAcross: canvas.pictures[line.canvas].put(at, line.y, line.color)
    else: canvas.pictures[line.canvas].put(line.x, at, line.color)

proc paintSlanted(canvas: PixelCanvas; line: DrawCommand) =
  ## Any other line, from left to right by Bresenham's rule. It has no gaps.
  var (x, y, toX, toY) = (line.x, line.y, line.toX, line.toY)
  if toX < x: (x, y, toX, toY) = (toX, toY, x, y)
  let (width, height) = (toX - x, abs(toY - y))
  let down = if y < toY: 1 else: -1
  let isSteep = width < height
  let (long, short) = (max(width, height), min(width, height))
  var error = 2 * short - long
  for _ in 0 .. long:
    canvas.pictures[line.canvas].put(x, y, line.color)
    let isAside = error >= 0
    error += 2 * (if isAside: short - long else: short)
    if isAside or not isSteep: inc x
    if isAside or isSteep: y += down

proc write(canvas: PixelCanvas; command: DrawCommand) =
  var left = command.textX
  template font: untyped = canvas.fonts[command.size]
  for letter, gap in command.text.lettersWithGaps(font.slantGap):
    let character = font.characters.findLetter(letter)
    for (x, y) in character.pixels:
      canvas.pictures[command.canvas].put(left + x, command.textY + y, command.color)
    left += max(character.width, command.leastRoom) + gap

proc keep(canvas: PixelCanvas; command: DrawCommand) =
  let (part, picture) = (command.part, canvas.pictures[command.canvas])
  var pixels = newStringOfCap(part.width * part.height)
  for y in part.y ..< part.y + part.height:
    for x in part.x ..< part.x + part.width: pixels.add char(picture.colorAt(x, y))
  canvas.kept[command.place] = pixels

proc show(canvas: PixelCanvas; target: Canvas; area: Area; pixels: string) =
  for i, color in pixels:
    canvas.pictures[target].put(area.x + i mod area.width, area.y + i div area.width, uint8(color))

proc carryOut*(canvas: PixelCanvas; command: DrawCommand) =
  ## Paint one command.
  case command.kind
  of fillCommand, shadeCommand: canvas.paintBox(command)
  of lineCommand:
    if command.x == command.toX or command.y == command.toY: canvas.paintStraight(command)
    else: canvas.paintSlanted(command)
  of textCommand: canvas.write(command)
  of keepCommand: canvas.keep(command)
  of putBackCommand: canvas.show(command.canvas, command.part, canvas.kept[command.place])
  of pictureCommand, pointerCommand:
    canvas.show(command.canvas, command.picture.area, command.picture.pixels)
  of showCommand: canvas.pictures[shownScreen][] = canvas.pictures[hiddenPage][]
  of paletteCommand: canvas.palette = command.palette[]
  of pointerShapeCommand, fadeCommand: discard
