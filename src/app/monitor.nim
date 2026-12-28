## The look of a CRT monitor of 1997.
##
## The picture has the original's own pixels, with the glow and the pointer among them. A program
## for the graphics card, `shaders/monitor.hlsl`, shows it as such a monitor did: its beam draws
## lines, and dots of phosphor shine in their own colors.
##
## Lines are only even if each has as many pixels of the window as the others, or if two have as
## many as the next two. So the picture may be a little smaller than the window. With less than two
## pixels for each, as on a Steam Deck, no size would do. Then the picture fills the window, and
## every other row of the window is a little darker, whatever is there.

import std/math
import ../ui/pictures
import graphics_programs, sdl, textures

type
  Monitor* = object
    renderer: Renderer
    program: GraphicsProgram
    picture: Texture ## to draw what is on it
  WindowSize* = tuple[width, height: int] ## in the window's own pixels
  Settings = object
    ## As in `shaders/monitor.hlsl`.
    scale, lines, dots, blur: cfloat

const
  leastForLines = 2.0 ## pixels of the window for each line
  leastForAll = 3.0 ## that a monitor has
  finelyDrawn = 5.0 ## From here on nobody sees that lines are uneven.
  # The more room there is, the more of a monitor can be seen:
  (weakLines, clearLines, fullLines) = (0.2, 0.3, 0.5)
  (weakDots, clearDots, fullDots) = (0.05, 0.1, 0.3)
  (sharp, soft) = (0.15, 0.4)

func fittingScale*(window: WindowSize): float =
  ## How many pixels of the window there can be for each of the picture's, across and down.
  min(window.width / pictureWidth, window.height / pictureHeight)

func monitorScale*(window: WindowSize): float =
  ## How many there are on the monitor.
  let fitting = window.fittingScale
  if fitting < leastForLines or fitting >= finelyDrawn: fitting else: floor(2 * fitting) / 2

func areaOnMonitor*(window: WindowSize): tuple[left, top, width, height: int] =
  ## Where the monitor's picture is: in the middle of the window, and 4:3.
  let scale = window.monitorScale
  let (width, height) = (int(round(scale * pictureWidth)), int(round(scale * pictureHeight)))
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
    result.picture = newTexture(renderer, pictureWidth, pictureHeight, TEXTUREACCESS_TARGET)

proc begin*(monitor: Monitor) = ensure setRenderTarget(monitor.renderer, monitor.picture)
  ## From now on everything is drawn in the picture on the monitor.

proc finish*(monitor: Monitor) = ensure setRenderTarget(monitor.renderer, nil)
  ## From now on everything is drawn in the window again.

func settingsFor(scale: float): Settings =
  let (lines, dots, blur) =
    if scale < leastForLines: (weakLines, weakDots, sharp)
    elif scale < leastForAll: (clearLines, clearDots, sharp)
    else: (fullLines, fullDots, soft)
  Settings(scale: scale, lines: lines, dots: dots, blur: blur)

proc show*(monitor: Monitor; window: WindowSize) =
  ## Show the picture in a window of this size, or in a texture that is drawn in now.
  monitor.program.set settingsFor(window.monitorScale)
  let place = window.areaOnMonitor
  var area = FRect(x: cfloat(place.left), y: cfloat(place.top), w: cfloat(place.width),
                   h: cfloat(place.height))
  monitor.program.draw(monitor.picture, addr area)

proc close*(monitor: var Monitor) = monitor.program.close
  ## Before its renderer is.
