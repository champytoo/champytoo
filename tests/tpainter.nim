## Paint what the original draws, without a graphics card, and compare it with its own pixels.

import std/sequtils
import app/[painter, sdl, textures]
import host/[computer, disk, drawing, graphics_card]
import ui/[areas, game_fonts]
import canvas, following, player, states, suites

{.push header: "<SDL3/SDL.h>".}
type SurfacePixels {.importc: "SDL_Surface".} = object
  pitch: cint
  pixels: pointer
proc createSurface(width, height, format: cint): ptr Surface {.importc: "SDL_CreateSurface".}
proc createSoftwareRenderer(surface: ptr Surface): ptr Renderer
  {.importc: "SDL_CreateSoftwareRenderer".}
{.pop.}

type
  Studio = object
    ## Somebody who plays, and a painter who paints what they get to see.
    renderer: ptr Renderer
    painter: Painter
    scale: int
    follower: Follower
    uncertain: seq[Area] ## where the painter means to differ
  Look = object
    ## The painted screen.
    scale: int
    pixels: seq[uint32]

const
  steps = 60
  mostDifference = 8 ## of 256 levels: a shade is not exactly the original's darker color
  firstCommonColor = 128 ## those before are the photo's

proc newStudio(follower: Follower; scale: int): Studio =
  result = Studio(follower: follower, scale: scale)
  result.renderer = createSoftwareRenderer(createSurface(1, 1, formatArgb8888))
  let fonts = result.follower.player.computer.disk.game.readGameFonts
  result.painter = newPainter(result.renderer, fonts, scale)

proc newStudio(state: State; scale: int): Studio = newStudio(follow(state), scale)

proc useScale(studio: var Studio; scale: int) =
  studio.scale = scale
  studio.painter.useScale(scale)

proc uncertainArea(line: DrawCommand): Area =
  ## Around a slanted line, whose edges the painter makes smooth.
  let (x, y) = (min(line.x, line.toX) - 1, min(line.y, line.toY) - 1)
  area(x, y, abs(line.x - line.toX) + 3, abs(line.y - line.toY) + 3)

proc paintNews(studio: var Studio) =
  ## Paint what the original has drawn since the last time.
  for command in studio.follower.commands:
    case command.kind
    of lineCommand:
      if command.x != command.toX and command.y != command.toY:
        studio.uncertain.add command.uncertainArea
    of pictureCommand:
      if command.picture.area.width == pictureWidth: studio.uncertain.setLen(0) # a new page
    of pointerCommand: studio.uncertain.add command.picture.area # which the window draws
    else: discard
  studio.painter.paint(studio.follower.commands)
  studio.follower.commands.setLen(0)

proc look(studio: Studio): Look =
  ensure setRenderTarget(studio.renderer, studio.painter.screen)
  let surface = renderReadPixels(studio.renderer, nil)
  ensure surface != nil
  defer: destroySurface(surface)
  let source = cast[ptr SurfacePixels](surface)
  result = Look(scale: studio.scale)
  result.pixels.setLen(source.pitch.int div sizeof(uint32) * pictureHeight * studio.scale)
  copyMem(addr result.pixels[0], source.pixels, result.pixels.len * sizeof(uint32))

func pixel(look: Look; x, y, partX, partY: int): uint32 =
  ## One of the pixels that stand for one of the original's.
  look.pixels[(y * look.scale + partY) * pictureWidth * look.scale + x * look.scale + partX]

func isSharp(look: Look; x, y: int): bool =
  ## Do all pixels that stand for one of the original's have the same color?
  let first = look.pixel(x, y, 0, 0)
  for partY in 0 ..< look.scale:
    for partX in 0 ..< look.scale:
      if look.pixel(x, y, partX, partY) != first: return false
  true

func distance(one, other: uint32): int =
  ## How far apart two colors are, in the part that differs most.
  for shift in [0, 8, 16]:
    result = max(result, abs(int((one shr shift) and 0xFF) - int((other shr shift) and 0xFF)))

func has(area: Area; x, y: int): bool =
  x in area.x ..< area.x + area.width and y in area.y ..< area.y + area.height

func isUncertain(studio: Studio; x, y: int): bool =
  ## May this pixel differ? The first of a row may, for the original draws some lines one pixel
  ## beyond the right edge, which comes out there.
  if x == 0: return true
  for area in studio.uncertain:
    if area.has(x, y): return true

func findDifference(studio: Studio; look: Look; withPhoto: bool): string =
  ## The first pixel that is not painted as the original draws it, or "".
  let canvas = studio.follower.canvas
  let middle = studio.scale div 2
  for i, index in canvas.pictures[shownScreen][]:
    let (x, y) = (i mod pictureWidth, i div pictureWidth)
    let isPhoto = index < firstCommonColor
    if isPhoto and not withPhoto: continue
    let color = look.pixel(x, y, middle, middle)
    let expected = canvas.palette[index].toPixel
    let isRight = distance(color, expected) < mostDifference and (isPhoto or look.isSharp(x, y))
    if not isRight and not studio.isUncertain(x, y):
      return $x & "," & $y & " is " & $color & ", not " & $expected

proc paintWalk(follower: Follower) =
  ## Go through many pages, and compare each. In the middle of a pixel that is painted as 3 by 3 a
  ## smoothed photo has the color of the original's.
  var studio = newStudio(follower, scale = 3)
  for step in 1 .. steps:
    let number = studio.follower.wander
    studio.paintNews
    checkpoint("step " & $step & ", control " & $number)
    require studio.findDifference(studio.look, withPhoto = true) == ""

suite "the painter":
  test "paints as the original draws, from the main menu":
    paintWalk(follow(mainMenu))

  test "paints as the original draws, from the choice of a team":
    paintWalk(follow(matchDay))

  test "paints what the port's own display shows":
    paintWalk(followPort(mainMenu))

  test "smooths photos":
    var studio = newStudio(mainMenu, scale = 3)
    studio.follower.wander
    studio.paintNews
    let look = studio.look
    let page = studio.follower.canvas.pictures[shownScreen]
    let photo = toSeq(0 ..< page[].len).filterIt(page[it] < firstCommonColor)
    let sharp = photo.countIt(look.isSharp(it mod pictureWidth, it div pictureWidth))
    check sharp < photo.len div 2

  test "keeps everything else sharp in another scale":
    var studio = newStudio(mainMenu, scale = 3)
    studio.follower.wander
    studio.paintNews
    for scale in [4, 2, 5, 3]:
      studio.useScale(scale)
      check studio.findDifference(studio.look, withPhoto = false) == ""
    studio.follower.wander
    studio.paintNews
    check studio.findDifference(studio.look, withPhoto = true) == ""
