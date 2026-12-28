## Carry out the commands of `ui/draw_commands.nim` pixel by pixel, which gives exactly the picture
## that the original draws.

import std/tables
import ../io/fonts
import ../ui/[areas, draw_commands, game_fonts, pictures]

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

proc paintBox(canvas: PixelCanvas; command: DrawCommand) =
  let (box, picture) = (command.box, canvas.pictures[command.canvas])
  for y in box.y ..< box.y + box.height:
    for x in box.x ..< box.x + box.width:
      let color = if command.kind == shadeCommand:
          picture[y * pictureWidth + x] xor command.color
        else: command.color
      picture.put(x, y, color)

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
  for letter in command.text:
    let character = canvas.fonts[command.size].characters[letter]
    for (x, y) in character.pixels:
      canvas.pictures[command.canvas].put(left + x, command.textY + y, command.color)
    left += max(character.width, command.leastRoom)

proc keep(canvas: PixelCanvas; command: DrawCommand) =
  let (part, picture) = (command.part, canvas.pictures[command.canvas])
  var pixels = newStringOfCap(part.width * part.height)
  for y in part.y ..< part.y + part.height:
    for x in part.x ..< part.x + part.width: pixels.add char(picture[y * pictureWidth + x])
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
  of paletteCommand: canvas.palette = command.palette
  of fontsCommand:
    for size, font in canvas.fonts.mpairs: font = command.font(size)
  of pointerShapeCommand, fadeCommand: discard
