## How the picture gets onto the screen: smaller without losing lines, or as on a CRT of 1997, and
## what is around it.

import std/math
import ../ui/[pictures, preferences]
import graphics_programs, sdl

# --- Shrinking ---
# Show a picture smaller than it was painted, so that every thin line counts for as much.
#
# Between two whole steps, such as 1067 pixels for the 640 of the original, the painter paints at
# the next larger one, and each pixel of the window is a mixture of up to four or nine. A small
# program for the graphics card counts each of them for as much as is covered of it. Without the
# program, the renderer only mixes those that are closest.
#
# The colors are mixed by the numbers that they are stored as. So light letters on a dark page lose
# about a tenth of their light. If the colors were mixed as light, the letters would keep it, but
# in the pixels at their edges, and then they look softer.

type Shrinker* = object
  program: GraphicsProgram

proc newShrinker*(renderer: Renderer): Shrinker =
  Shrinker(program: renderer.newGraphicsProgram(shrinkProgram))

func works*(shrinker: Shrinker): bool = shrinker.program.works
  ## Does the graphics card take the program?

proc draw*(shrinker: Shrinker; picture: Texture) =
  ## Draw a picture that fills the window, or whatever is drawn in now.
  ensure setTextureScaleMode(picture, SCALEMODE_LINEAR)
  shrinker.program.draw(picture)
  ensure setTextureScaleMode(picture, SCALEMODE_PIXELART)

proc close*(shrinker: var Shrinker) = shrinker.program.close
  ## Before its renderer is.

# --- Smaller copies ---

proc newHalves(renderer: Renderer; halves: var openArray[Texture]) =
  ## Each has half the width and half the height of the one before, and the first one of the
  ## original's picture.
  for i, half in halves.mpairs:
    half = newTexture(renderer, pictureWidth shr (i + 1), pictureHeight shr (i + 1),
                      TEXTUREACCESS_TARGET, SCALEMODE_LINEAR)

proc copy(renderer: Renderer; picture, target: Texture) =
  ensure setRenderTarget(renderer, target)
  ensure renderTexture(renderer, picture, nil, nil)

proc shrink(renderer: Renderer; picture: Texture; halves: openArray[Texture]) =
  ## Draw the picture in all of them. The larger they are drawn again, the more blurred they are.
  let target = getRenderTarget(renderer)
  ensure setTextureScaleMode(picture, SCALEMODE_LINEAR)
  for i, half in halves: renderer.copy(if i == 0: picture else: halves[i - 1], half)
  ensure setTextureScaleMode(picture, SCALEMODE_PIXELART)
  ensure setRenderTarget(renderer, target)

# --- Surroundings ---
# What fills the bars beside the picture, or above and below it, where the screen is not 4:3. It is
# the picture itself, so large that it covers everything, but blurred and dim. So the picture does
# not end in black.

type
  WindowSize* = tuple[width, height: int] ## in the window's own pixels
  Surroundings* = object
    renderer: Renderer
    halves: array[5, Texture]

const
  smoothest = 1 ## the half that is shown in the end
  brightness = 0.45 ## of what is around the picture

proc newSurroundings*(renderer: Renderer): Surroundings =
  result = Surroundings(renderer: renderer)
  renderer.newHalves(result.halves)

proc draw*(surroundings: Surroundings; picture: Texture; window: WindowSize; light = 1.0) =
  ## Fill a window of this size, or a texture that is drawn in now, before the picture itself is
  ## drawn in its middle. With less `light` it is darker.
  let (renderer, target) = (surroundings.renderer, getRenderTarget(surroundings.renderer))
  template halves: untyped = surroundings.halves
  renderer.shrink(picture, halves)
  # If the smallest one grows by one step after the other, nobody sees its pixels any more.
  for i in countdown(halves.high, smoothest + 1): renderer.copy(halves[i], halves[i - 1])
  ensure setRenderTarget(renderer, target)
  let scale = max(window.width / pictureWidth, window.height / pictureHeight)
  let (width, height) = (scale * pictureWidth, scale * pictureHeight)
  var area = FRect(x: cfloat((window.width.float - width) / 2),
                   y: cfloat((window.height.float - height) / 2), w: cfloat(width),
                   h: cfloat(height))
  let shade = cfloat(brightness * light)
  ensure setTextureColorModFloat(halves[smoothest], shade, shade, shade)
  ensure renderTexture(renderer, halves[smoothest], nil, addr area)
  ensure setTextureColorModFloat(halves[smoothest], 1, 1, 1)

# --- Monitor ---
# The look of a CRT monitor of 1997.
#
# A program for the graphics card, `shaders/monitor.hlsl`, shows the picture as such a monitor did:
# its beam draws lines, and dots of phosphor shine in their own colors. Then the picture is added to
# itself, weak and blurred, as bright things shone on what was around them.
#
# The picture is the same as without a monitor, and has the size that it has in the window. So the
# effects change nothing about how photos and letters are scaled.
#
# The player can choose how strong each of these effects is.
#
# Each line shows about two rows of the picture. Lines are only even if two of them have a whole
# number of the window's pixels, so they can be a little lower than the rows, which nobody sees.

type
  Monitor* = object
    renderer: Renderer
    program: GraphicsProgram
    picture: Texture ## to draw what is on it
    size: WindowSize ## how large that is, as in the window
    halves: array[4, Texture] ## the same, each half as large as the one before
  MonitorSettings = object
    ## As in `shaders/monitor.hlsl`.
    scale, lineShare, dotShare, coloring, spreading, edge, dotWidth, lineHeight: cfloat

const
  rowsOfLine = 2.0 ## of the original's picture
  leastForEven = 2.0 ## pixels for each of the original's: with fewer, lines may be uneven
  finelyDrawn = 5.0 ## From here on nobody sees that they are.
  steps = 2.0 ## in a pixel, for the heights of even lines
  dotWidth = 4.0 ## of three phosphors, on a screen that is not finer than usual
  leastDotWidth = 3.0 ## a pixel for each of the three
  leastForLines = 1.5 ## In a smaller window there is no room for them.
  glowing = 1 .. 3 ## the halves that are added, as the largest is hardly blurred
  strengths: array[CrtEffect, array[EffectLevel, float]] = [
    scanlines: [0.0, 0.06, 0.13, 0.35],
    phosphorDots: [0.0, 0.08, 0.15, 0.3],
    glow: [0.0, 0.02, 0.038, 0.1], # the part of each half that is added
    monitorColors: [0.0, 0.25, 0.5, 1.0],
    highlights: [0.0, 0.012, 0.025, 0.08],
    softness: [0.0, 0.09, 0.2, 0.4]]
    ## Those of the classic look were chosen by eye: the middle glow and highlights, and else the
    ## weakest ones.

func fittingScale*(window: WindowSize): float =
  ## How many pixels of the window there can be for each of the picture's, across and down.
  min(window.width / pictureWidth, window.height / pictureHeight)

func lineHeight*(window: WindowSize): float =
  ## How many pixels of the window a line of the beam has.
  let scale = window.fittingScale
  let height = rowsOfLine * scale
  if scale < leastForEven or scale >= finelyDrawn: height else: floor(steps * height) / steps

func isSoft*(screen: WindowSize): bool =
  ## Are the edges of letters soft when the picture fills this screen? With less than two pixels for
  ## each of the picture's, that is more than the weakest `softness` does on a finer one. A handheld
  ## may call its width its height.
  let (width, height) = (max(screen.width, screen.height), min(screen.width, screen.height))
  (width, height).fittingScale > 1 and (width, height).fittingScale < leastForEven

func areaOnMonitor*(window: WindowSize): tuple[left, top, width, height: int] =
  ## Where the monitor's picture is: in the middle of the window, and 4:3.
  ## Parts of a pixel are left out, as SDL does without a monitor. If the picture were one pixel
  ## wider, letters would be scaled in another way.
  func whole(size: float): int = int(size + 0.001) # A product may be a tiny bit too small.
  let scale = window.fittingScale
  let (width, height) = (whole(scale * pictureWidth), whole(scale * pictureHeight))
  ((window.width - width) div 2, (window.height - height) div 2, width, height)

func works*(monitor: Monitor): bool = monitor.program.works
  ## Does the graphics card take the program?

proc newMonitor*(renderer: Renderer): Monitor =
  ## Without a program it shows nothing: ask whether it `works`.
  result = Monitor(renderer: renderer, program: renderer.newGraphicsProgram(monitorProgram))
  if result.works: renderer.newHalves(result.halves)

proc begin*(monitor: var Monitor; window: WindowSize) =
  ## From now on everything is drawn in the picture on the monitor of such a window. All places are
  ## those of the original's picture.
  let area = window.areaOnMonitor
  if monitor.size != (area.width, area.height):
    if monitor.picture != nil: destroyTexture(monitor.picture)
    monitor.size = (area.width, area.height)
    monitor.picture = newTexture(monitor.renderer, area.width, area.height, TEXTUREACCESS_TARGET)
  ensure setRenderTarget(monitor.renderer, monitor.picture)
  ensure setRenderLogicalPresentation(monitor.renderer, pictureWidth, pictureHeight,
                                      LOGICAL_PRESENTATION_STRETCH)

proc finish*(monitor: Monitor) = ensure setRenderTarget(monitor.renderer, nil)
  ## From now on everything is drawn in the window again.

proc addGlow(monitor: Monitor; area: ptr FRect; share: float) =
  ## Let what is bright shine on what is around it.
  monitor.renderer.shrink(monitor.picture, monitor.halves)
  for half in monitor.halves[glowing]:
    ensure setTextureBlendMode(half, BLENDMODE_ADD)
    ensure setTextureAlphaModFloat(half, cfloat(share))
    ensure renderTexture(monitor.renderer, half, nil, area)
    ensure setTextureAlphaModFloat(half, 1)
    ensure setTextureBlendMode(half, BLENDMODE_NONE)

proc show*(monitor: Monitor; window: WindowSize; effects = classicEffects;
           fineness = 1.0) =
  ## Show the picture in a window of this size, or in a texture that is drawn in now. The `fineness`
  ## of a screen is 2 if its pixels are half as large as usual. The dots are as large on each, as
  ## those of a real monitor were: if they were as small as such pixels, nobody could see them.
  func strength(effect: CrtEffect): float = strengths[effect][effects[effect]]
  let scale = window.fittingScale
  monitor.program.set MonitorSettings(
    scale: scale, lineShare: if scale < leastForLines: 0.0 else: scanlines.strength,
    dotShare: phosphorDots.strength, coloring: monitorColors.strength,
    spreading: highlights.strength, edge: 1 + scale * softness.strength,
    dotWidth: max(leastDotWidth, round(dotWidth * fineness)), lineHeight: window.lineHeight)
  let place = window.areaOnMonitor
  var area = FRect(x: cfloat(place.left), y: cfloat(place.top), w: cfloat(place.width),
                   h: cfloat(place.height))
  monitor.program.draw(monitor.picture, addr area)
  if effects[glow] != noEffect: monitor.addGlow(addr area, glow.strength)

proc close*(monitor: var Monitor) = monitor.program.close
  ## Before its renderer is.
