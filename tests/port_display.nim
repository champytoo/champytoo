## The port's display without the original: a script does what the player does, and all that is
## painted goes to a canvas.

import std/times
import app/[exchange, photos, pixel_canvas, shown_game, window_display]
import io/game_files
import sim/random
import ui/[areas, controls, draw_commands, game_fonts, mouse, pictures]
import scripts
from folders import gameFolder

type Studio* = object
  files*: GameFiles
  script*: Script
  exchange: Exchange
  display*: WindowDisplay
  canvas*: PixelCanvas

const photoLuck = 1997'u32

proc newStudio*(game = ShownGame(); gameFolder = gameFolder): Studio =
  result = Studio(files: openGameFiles(gameFolder), script: newScript(), exchange: newExchange())
  let fonts = readGameFonts()
  result.canvas = newPixelCanvas(fonts)
  result.display = newWindowDisplay(result.exchange, result.script,
                                    newPhotos(result.files, Random(state: photoLuck)),
                                    fonts.measure, game)

proc paint*(studio: Studio): ref Picture =
  ## What the player sees now.
  for command in studio.exchange.takeDrawings: studio.canvas.carryOut(command)
  result = new Picture
  result[] = studio.canvas.pictures[shownScreen][]

proc controls*(studio: Studio): seq[Control] = studio.exchange.readControls

proc move*(script: Script; x, y: int; buttons: set[MouseButton] = {}; pause = DurationZero) =
  script.move(MouseState(x: x, y: y, buttons: buttons), pause)

proc click*(script: Script; area: Area; button = leftButton; pause = DurationZero) =
  ## Click in the middle.
  let (x, y) = (area.x + area.width div 2, area.y + area.height div 2)
  script.move(x, y, pause = pause)
  for buttons in [{button}, {}]: script.move(x, y, buttons)

