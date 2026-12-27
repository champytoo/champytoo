## Carry out the commands of `host/drawing.nim` in plain memory, pixel by pixel.

import std/tables
import host/[drawing, game_fonts, graphics_card, layout]
import io/fonts
import ui/areas

type PlainCanvas* = ref object
  pictures*: array[Canvas, ref Picture]
  palette*: Palette
  counts*: CountTable[string] ## of the commands, to tell what a test has tried
  kept: Table[Address, string]
  fonts: GameFonts

const solidLine = 0xFFFF'u16

proc newPlainCanvas*(fonts: GameFonts): PlainCanvas =
  result = PlainCanvas(fonts: fonts)
  for picture in result.pictures.mitems: new picture

proc describe(command: DrawCommand): string =
  ## The kind of a command, with what is special about it.
  result = $command.kind
  case command.kind
  of lineCommand:
    if command.pattern != solidLine: result.add " with gaps"
  of textCommand:
    if command.leastRoom != 0: result.add " with room"
  of keepCommand, putBackCommand: result.add " " & $command.canvas
  of pictureCommand:
    result.add " " & $command.picture.area.width & "x" & $command.picture.area.height
  else: discard

template page(canvas: PlainCanvas): untyped = canvas.pictures[hiddenPage]

template pixel(picture: ref Picture; x, y: int): uint8 = picture[y * pictureWidth + x]

proc drawBox(canvas: PlainCanvas; command: DrawCommand) =
  let box = command.box
  for y in box.y ..< box.y + box.height:
    for x in box.x ..< box.x + box.width:
      if command.kind == shadeCommand:
        canvas.page.pixel(x, y) = canvas.page.pixel(x, y) xor command.color
      else: canvas.page.pixel(x, y) = command.color

proc drawStraight(canvas: PlainCanvas; line: DrawCommand) =
  ## A line along a row or a column, with gaps where its pattern has them.
  let isAcross = line.y == line.toY
  let ends = if isAcross: (line.x, line.toX) else: (line.y, line.toY)
  for at in min(ends[0], ends[1]) .. max(ends[0], ends[1]):
    if (line.pattern and (1'u16 shl (at and 15))) == 0: continue
    if isAcross: canvas.page.pixel(at, line.y) = line.color
    else: canvas.page.pixel(line.x, at) = line.color

proc drawSlanted(canvas: PlainCanvas; line: DrawCommand) =
  ## Any other line, from left to right by Bresenham's rule. It has no gaps.
  var (x, y, toX, toY) = (line.x, line.y, line.toX, line.toY)
  if toX < x: (x, y, toX, toY) = (toX, toY, x, y)
  let (width, height) = (toX - x, abs(toY - y))
  let down = if y < toY: 1 else: -1
  let isSteep = width < height
  let (long, short) = (max(width, height), min(width, height))
  var error = 2 * short - long
  for _ in 0 .. long:
    canvas.page.pixel(x, y) = line.color
    let isAside = error >= 0
    error += 2 * (if isAside: short - long else: short)
    if isAside or not isSteep: inc x
    if isAside or isSteep: y += down

proc drawText(canvas: PlainCanvas; command: DrawCommand) =
  var left = command.textX
  for letter in command.text:
    let character = canvas.fonts[command.size].characters[letter]
    doAssert character.width > 0, "the font has no " & letter
    for (x, y) in character.pixels:
      canvas.page.pixel(left + x, command.textY + y) = command.color
    left += max(character.width, command.leastRoom)

proc keepPart(canvas: PlainCanvas; command: DrawCommand) =
  var pixels: string
  for y in command.part.y ..< command.part.y + command.part.height:
    for x in command.part.x ..< command.part.x + command.part.width:
      pixels.add char(canvas.pictures[command.canvas].pixel(x, y))
  canvas.kept[command.memory] = pixels

proc put(canvas: PlainCanvas; target: Canvas; area: Area; pixels: string) =
  for i, color in pixels:
    canvas.pictures[target].pixel(area.x + i mod area.width, area.y + i div area.width) =
      uint8(color)

proc carryOut*(canvas: PlainCanvas; command: DrawCommand) =
  canvas.counts.inc command.describe
  case command.kind
  of fillCommand, shadeCommand: canvas.drawBox(command)
  of lineCommand:
    if command.x == command.toX or command.y == command.toY: canvas.drawStraight(command)
    else: canvas.drawSlanted(command)
  of textCommand: canvas.drawText(command)
  of keepCommand: canvas.keepPart(command)
  of putBackCommand: canvas.put(command.canvas, command.part, canvas.kept[command.memory])
  of pictureCommand, pointerCommand:
    canvas.put(command.canvas, command.picture.area, command.picture.pixels)
  of showCommand: canvas.pictures[shownScreen][] = canvas.pictures[hiddenPage][]
  of paletteCommand: canvas.palette = command.palette
  of pointerShapeCommand: discard
