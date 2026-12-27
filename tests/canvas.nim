## A canvas of pixels that counts what was painted on it, to tell what a test has tried.

import std/tables
import app/pixel_canvas
import ui/[areas, draw_commands, game_fonts, pictures]

type PlainCanvas* = ref object
  canvas: PixelCanvas
  counts*: CountTable[string] ## of the commands

proc newPlainCanvas*(fonts: GameFonts): PlainCanvas = PlainCanvas(canvas: newPixelCanvas(fonts))

func pictures*(canvas: PlainCanvas): array[Canvas, ref Picture] = canvas.canvas.pictures

func palette*(canvas: PlainCanvas): Palette = canvas.canvas.palette

proc describe(command: DrawCommand): string =
  ## The kind of a command, with what is special about it.
  result = $command.kind
  case command.kind
  of lineCommand:
    if command.pattern != wholeLine: result.add " with gaps"
  of textCommand:
    if command.leastRoom != 0: result.add " with room"
  of keepCommand, putBackCommand: result.add " " & $command.canvas
  of pictureCommand:
    result.add " " & $command.picture.area.width & "x" & $command.picture.area.height
  else: discard

proc carryOut*(canvas: PlainCanvas; command: DrawCommand) =
  canvas.counts.inc command.describe
  canvas.canvas.carryOut(command)
