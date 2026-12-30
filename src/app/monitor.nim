## How the picture gets onto the screen: smaller without losing lines, or as on a CRT of 1997.

import std/math
import ../ui/[pictures, preferences]
import graphics_programs, sdl

# --- Shrinking ---
# Show a picture smaller than it was painted, without its thin lines getting darker.
#
# Between two whole steps, such as 1067 pixels for the 640 of the original, the painter paints at
# the next larger one, and each pixel of the window is a mixture of up to four or nine. Mixed by
# the numbers that colors are stored as, light letters on a dark page lose a tenth of their light,
# and unevenly. A small program for the graphics card mixes them as light instead. Without it, the
# renderer mixes the colors by their numbers.

type
  Shrinker* = object
    program: GraphicsProgram
  Strength* = range[0.0 .. 1.0]
    ## How far colors are mixed as light: 1 loses none, and with less edges are a little sharper.
  ShrinkSettings = object
    ## As in `shaders/shrink.hlsl`.
    strength: cfloat

proc newShrinker*(renderer: Renderer; strength: Strength = 1): Shrinker =
  result = Shrinker(program: renderer.newGraphicsProgram(shrinkProgram))
  if result.program.works: result.program.set ShrinkSettings(strength: strength)

func mixesLight*(shrinker: Shrinker): bool = shrinker.program.works
  ## Can it mix colors as light at all?

proc draw*(shrinker: Shrinker; picture: Texture) =
  ## Draw a picture that fills the window, or whatever is drawn in now.
  ensure setTextureScaleMode(picture, SCALEMODE_LINEAR)
  shrinker.program.draw(picture)
  ensure setTextureScaleMode(picture, SCALEMODE_PIXELART)

proc close*(shrinker: var Shrinker) = shrinker.program.close
  ## Before its renderer is.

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
# Lines are only even if two of them have a whole number of the window's pixels. So the picture may
# be a little smaller than the window. With less than two pixels for each of its own, as on a Steam
# Deck, that would cost too much room. Then it fills the window, and nobody sees that the lines
# differ a little.

type
  Monitor* = object
    renderer: Renderer
    program: GraphicsProgram
    picture: Texture ## to draw what is on it
    size: WindowSize ## how large that is, as in the window
    halves: array[4, Texture] ## the same, each half as large as the one before
  WindowSize* = tuple[width, height: int] ## in the window's own pixels
  MonitorSettings = object
    ## As in `shaders/monitor.hlsl`.
    scale, lineShare, dotShare, coloring, spreading, edge, dotWidth: cfloat

const
  leastForEven = 2.0 ## From here on the picture may be smaller, to have even lines.
  finelyDrawn = 5.0 ## From here on nobody sees that lines are uneven.
  steps = 4.0 ## to the next scale with even lines
  dotWidth = 4.0 ## on a screen that is not finer than usual
  leastForLines = 1.5 ## In a smaller window there is no room for them.
  glowing = 1 .. 3 ## the halves that are added, as the largest is hardly blurred
  strengths: array[CrtEffect, array[EffectLevel, float]] = [
    scanlines: [0.0, 0.06, 0.13, 0.35],
    phosphorDots: [0.0, 0.08, 0.15, 0.3],
    glow: [0.0, 0.02, 0.038, 0.1], # the part of each half that is added
    monitorColors: [0.0, 0.25, 0.5, 1.0],
    highlights: [0.0, 0.012, 0.025, 0.08],
    softness: [0.0, 0.09, 0.2, 0.4]]
    ## The user chose those of the classic look by eye: the weakest lines, dots and softness, and
    ## else the middle ones.

func fittingScale*(window: WindowSize): float =
  ## How many pixels of the window there can be for each of the picture's, across and down.
  min(window.width / pictureWidth, window.height / pictureHeight)

func monitorScale*(window: WindowSize): float =
  ## How many there are on the monitor.
  let fitting = window.fittingScale
  if fitting < leastForEven or fitting >= finelyDrawn: fitting
  else: floor(steps * fitting) / steps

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
  let scale = window.monitorScale
  let (width, height) = (whole(scale * pictureWidth), whole(scale * pictureHeight))
  ((window.width - width) div 2, (window.height - height) div 2, width, height)

func placeOnMonitor*(window: WindowSize; x, y: float): tuple[x, y: float] =
  ## The place on the monitor's picture for one on a picture that is as large as fits. Both have
  ## the same middle.
  let ratio = window.fittingScale / window.monitorScale
  const (middleX, middleY) = (pictureWidth / 2, pictureHeight / 2)
  (middleX + ratio * (x - middleX), middleY + ratio * (y - middleY))

func works*(monitor: Monitor): bool = monitor.program.works
  ## Does the graphics card take the program?

proc newMonitor*(renderer: Renderer): Monitor =
  ## Without a program it shows nothing: ask whether it `works`.
  result = Monitor(renderer: renderer, program: renderer.newGraphicsProgram(monitorProgram))
  if result.works:
    for i, half in result.halves.mpairs:
      half = newTexture(renderer, pictureWidth shr (i + 1), pictureHeight shr (i + 1),
                        TEXTUREACCESS_TARGET, SCALEMODE_LINEAR)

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

proc blur(monitor: Monitor) =
  ## Make the smaller pictures. The larger they are drawn again, the more blurred they are.
  let target = getRenderTarget(monitor.renderer)
  var larger = monitor.picture
  ensure setTextureScaleMode(larger, SCALEMODE_LINEAR)
  for half in monitor.halves:
    ensure setRenderTarget(monitor.renderer, half)
    ensure renderTexture(monitor.renderer, larger, nil, nil)
    larger = half
  ensure setTextureScaleMode(monitor.picture, SCALEMODE_PIXELART)
  ensure setRenderTarget(monitor.renderer, target)

proc addGlow(monitor: Monitor; area: ptr FRect; share: float) =
  ## Let what is bright shine on what is around it.
  monitor.blur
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
  let scale = window.monitorScale
  monitor.program.set MonitorSettings(
    scale: scale, lineShare: if scale < leastForLines: 0.0 else: scanlines.strength,
    dotShare: phosphorDots.strength, coloring: monitorColors.strength,
    spreading: highlights.strength, edge: 1 + scale * softness.strength,
    dotWidth: max(3, round(dotWidth * fineness)))
  let place = window.areaOnMonitor
  var area = FRect(x: cfloat(place.left), y: cfloat(place.top), w: cfloat(place.width),
                   h: cfloat(place.height))
  monitor.program.draw(monitor.picture, addr area)
  if effects[glow] != noEffect: monitor.addGlow(addr area, glow.strength)

proc close*(monitor: var Monitor) = monitor.program.close
  ## Before its renderer is.
