## Going from one photo to the next through a dark screen.
##
## Needs nothing of the original.

import std/sequtils
import app/[exchange, fading, photos, window_display]
import io/game_files
import sim/random
import ui/[areas, colors, display, draw_commands, game_fonts, page]
import invented_files, scripts, suites

const
  halfTime = fadeTime / 2
  fade = DrawCommand(kind: fadeCommand)
  dot = DrawCommand(kind: fillCommand, box: area(0, 0, 1, 1), color: uint8(white))

func kinds(commands: seq[DrawCommand]): seq[DrawCommandKind] = commands.mapIt(it.kind)

proc countFades(preferences: set[Preference]; files: varargs[string]): int =
  ## How often the screen is to go dark while pages with these photos are shown.
  let exchange = newExchange()
  let gameFiles = openGameFiles(inventedFolder)
  let display = newWindowDisplay(exchange, newScript(),
                                 newPhotos(gameFiles, Random(state: 1)),
                                 gameFiles.readGameFonts.measure)
  display.preferences = preferences
  for file in files:
    var page = newPage(display.lettering)
    page.photo = Photo(file: file)
    display.show(page)
    display.finish
  exchange.takeDrawings.countIt(it.kind == fadeCommand)

suite "a fade":
  test "lets what follows wait until the screen is dark, and then come back":
    var fading = Fading()
    check fading.takeReady(@[dot]).kinds == [fillCommand]
    check not fading.isOn
    check fading.takeReady(@[fade, dot]).len == 0
    fading.goOn(halfTime)
    check fading.darkness in 0.49 .. 0.51
    check fading.takeReady(@[dot]).len == 0
    fading.goOn(fadeTime)
    check fading.darkness == 1
    check fading.takeReady(@[]).kinds == [fadeCommand, fillCommand, fillCommand]
    fading.goOn(halfTime)
    check fading.takeReady(@[dot]).kinds == [fillCommand]
    fading.goOn(fadeTime)
    check not fading.isOn

  test "comes when another photo is behind the next page, if the player wants it":
    let photos = ["GEN_1.PCX", "GEN_1.PCX", "GEN_2.PCX", "GEN_1.PCX"]
    check countFades({screenFades}, photos) == 3
    check countFades({}, photos) == 0
