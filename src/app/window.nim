## The window: it shows the picture as large as fits, always 4:3, and tells what the player does.
##
## It shows what the painter paints, or each pixel as the original had it, or those pixels as on a
## monitor of the time.

import std/[math, options]
import ../ui/[areas, draw_commands, game_fonts, mouse, pictures]
import about, fading, glow, graphics_programs, input_devices, monitor, painter,
       pixel_canvas, player_event, sdl, shrinking, textures

type
  GameWindow* = object
    window: Window
    renderer: Renderer
    devices: InputDevices
    painter: Painter
    shrinker: Shrinker ## of what is painted, to the size of the window
    canvas: PixelCanvas ## the same pictures with the original's own pixels
    pixels: Texture ## what is on its screen
    showsPixels: bool ## and not what is painted
    monitor: Monitor
    hasCrtLook: bool ## Does the player want the monitor? It shows the same pixels.
    pointer: Option[MouseState] ## none while the game computes
    selected: Option[Area] ## what glows
    fading: Fading
    waitCursor: Cursor ## the system's, while the game computes
    hasNews: bool ## since the window was last drawn

const
  startWidth = 960
  startHeight = 720
  smallestWidth = 320
  smallestHeight = 240
  patience = 5'i32 ## milliseconds to wait for the player before looking at the game again

proc `=copy`(target: var GameWindow; source: GameWindow) {.error.}

proc fitPicture(renderer: Renderer) =
  ## Whatever is drawn in the window has places on the picture, which is as large as fits.
  ensure setRenderLogicalPresentation(renderer, pictureWidth, pictureHeight,
                                      LOGICAL_PRESENTATION_LETTERBOX)

proc openRenderer(window: var GameWindow; title: string) =
  ## Show an empty window that can be drawn in.
  introduce()
  ensure init(INIT_VIDEO or INIT_GAMEPAD)
  window.window = createWindow(cstring(title), startWidth, startHeight,
                               WINDOW_RESIZABLE or WINDOW_HIGH_PIXEL_DENSITY)
  ensure window.window != nil
  window.window.showIcon
  window.renderer = window.window.newProgramRenderer
  ensure setWindowMinimumSize(window.window, smallestWidth, smallestHeight)
  window.renderer.fitPicture
  discard setRenderVSync(window.renderer, 1) # without it the picture only tears

proc size(window: GameWindow): WindowSize =
  ## In its own pixels.
  var width, height: cint
  ensure getRenderOutputSize(window.renderer, width, height)
  (width.int, height.int)

proc bestScale(window: GameWindow): int =
  ## How many pixels to paint for each of the original's.
  max(1, ceil(window.size.fittingScale).int)

proc open*(window: var GameWindow; title: string; fonts: GameFonts; lightMixing: Strength = 1) =
  ## Show the window, with nothing in it yet.
  window.openRenderer(title)
  window.painter = newPainter(window.renderer, fonts, window.bestScale)
  window.shrinker = newShrinker(window.renderer, lightMixing)
  window.monitor = newMonitor(window.renderer)
  window.canvas = newPixelCanvas(fonts)
  window.pixels = newTexture(window.renderer, pictureWidth, pictureHeight, TEXTUREACCESS_STREAMING)
  window.waitCursor = createSystemCursor(SYSTEM_CURSOR_WAIT)
  discard setCursor(window.waitCursor)
  discard hideCursor() # there is another while the game does not compute
  ensure startTextInput(window.window)

proc close*(window: var GameWindow) =
  window.shrinker.close
  window.monitor.close
  destroyRenderer(window.renderer) # and its textures
  destroyWindow(window.window)
  sdl.quit()

proc paint*(window: var GameWindow; commands: seq[DrawCommand]) =
  ## Paint what the game has drawn, both ways, or keep it until the screen is dark. The pointer of
  ## the original is not needed.
  let commands = window.fading.takeReady(commands)
  if commands.len == 0: return
  window.painter.paint(commands)
  for command in commands:
    if command.kind != pointerCommand: window.canvas.carryOut(command)
  window.hasNews = true

proc letPass*(window: var GameWindow; seconds: float) =
  ## Go on with what changes by itself.
  if not window.fading.isOn: return
  window.fading.goOn(seconds)
  window.hasNews = true

proc fillPixels(window: GameWindow) =
  ## Give the canvas's screen to the renderer.
  let picture = window.canvas.pictures[shownScreen]
  var pixels {.noinit.}: array[pictureWidth * pictureHeight, uint32]
  for i, index in picture[]: pixels[i] = window.canvas.palette[index].toPixel
  window.pixels.fill(pixels, pictureWidth)

proc switchPicture*(window: var GameWindow) =
  ## Change between the painted picture and the original's own pixels.
  window.showsPixels = not window.showsPixels
  window.hasNews = true

proc useCrtLook*(window: var GameWindow; isWanted: bool) =
  ## Show the picture as on a monitor of the time, if the graphics card can do that.
  if isWanted == window.hasCrtLook: return
  window.hasCrtLook = isWanted
  window.hasNews = true

func isOnMonitor(window: GameWindow): bool =
  ## Whoever switches to the original's own pixels sees them as they are.
  window.hasCrtLook and window.monitor.works and not window.showsPixels

proc showPointer*(window: var GameWindow; mouse: MouseState; busy: bool) =
  ## The game does not see the pointer move while it computes, so show another meanwhile.
  let pointer = if busy: none(MouseState) else: some(mouse)
  if pointer == window.pointer: return
  if pointer.isNone != window.pointer.isNone:
    discard if pointer.isNone: showCursor() else: hideCursor()
  window.pointer = pointer
  window.hasNews = true

proc select*(window: var GameWindow; area: Option[Area]) =
  ## Let a part of the picture glow, or nothing.
  if area == window.selected: return
  window.selected = area
  window.hasNews = true

proc darken(renderer: Renderer; darkness: float) =
  ## Lay black over the whole picture.
  if darkness == 0: return
  let all = FRect(w: pictureWidth, h: pictureHeight)
  ensure setRenderDrawBlendMode(renderer, BLENDMODE_BLEND)
  ensure setRenderDrawColor(renderer, 0, 0, 0, uint8(darkness * 255))
  ensure renderFillRect(renderer, addr all)
  ensure setRenderDrawBlendMode(renderer, BLENDMODE_NONE)

proc clear(renderer: Renderer) =
  ensure setRenderDrawColor(renderer, 0, 0, 0, uint8.high)
  ensure renderClear(renderer)

proc drawPicture(window: GameWindow) =
  ## Draw the picture with all that lies on it. On the monitor the pointer has whole pixels too.
  window.renderer.clear
  if window.showsPixels or window.isOnMonitor:
    window.fillPixels
    ensure renderTexture(window.renderer, window.pixels, nil, nil)
  else:
    window.shrinker.draw(window.painter.screen)
  if window.selected.isSome and not window.fading.isGoingDark:
    window.renderer.paintGlow(window.selected.get)
  if window.pointer.isSome:
    let (x, y) = window.devices.exactPlace(window.pointer.get)
    if window.isOnMonitor: window.painter.drawPointer(floor(x), floor(y))
    else: window.painter.drawPointer(x, y)
  window.renderer.darken(window.fading.darkness)

proc draw(window: GameWindow) =
  ## Draw what the window shows, behind the scenes.
  if not window.isOnMonitor:
    window.drawPicture
    return
  window.monitor.begin
  window.drawPicture
  window.monitor.finish
  window.renderer.clear
  ensure setRenderLogicalPresentation(window.renderer, 0, 0, LOGICAL_PRESENTATION_DISABLED)
  window.monitor.show(window.size)
  window.renderer.fitPicture

proc refresh*(window: var GameWindow) =
  ## Show what is new, if anything is.
  if not window.hasNews: return
  window.hasNews = false
  window.painter.useScale(window.bestScale)
  window.draw
  ensure renderPresent(window.renderer)

proc toggleFullscreen*(window: GameWindow) =
  ## Fill the screen, or go back to a window.
  let isFull = (getWindowFlags(window.window) and WINDOW_FULLSCREEN) != 0
  ensure setWindowFullscreen(window.window, not isFull)

proc savePicture*(window: GameWindow; path: string) =
  ## Save what the window shows as a PNG file.
  window.draw
  let surface = renderReadPixels(window.renderer, nil)
  ensure surface != nil
  defer: destroySurface(surface)
  ensure savePNG(surface, cstring(path))

proc findPlace(window: GameWindow; event: var Event) =
  ## Give an event of the mouse its place on the picture.
  discard convertEventToRenderCoordinates(window.renderer, event)
  if not window.isOnMonitor: return
  template toMonitor(place: untyped) =
    let (x, y) = window.size.placeOnMonitor(place.x, place.y)
    (place.x, place.y) = (cfloat(x), cfloat(y))
  case event.`type`
  of EVENT_MOUSE_MOTION: toMonitor(event.motion)
  of EVENT_MOUSE_BUTTON_DOWN, EVENT_MOUSE_BUTTON_UP: toMonitor(event.button)
  else: discard

proc nextEvents*(window: var GameWindow): seq[PlayerEvent] =
  ## What the player has done since the last time. Waits a moment if that is nothing.
  var event: Event
  var isThere = waitEventTimeout(event, patience)
  result = @[]
  while isThere:
    if event.`type` in EVENT_WINDOW_FIRST .. EVENT_WINDOW_LAST: window.hasNews = true
    window.findPlace(event)
    let events = window.devices.toPlayerEvents(event)
    if event.`type` == EVENT_MOUSE_MOTION: window.hasNews = true # also between two pixels
    result.add events
    isThere = pollEvent(event)

proc showProblem*(title, message: string) =
  ## Tell the player what is wrong when there is no window to do it in.
  discard showSimpleMessageBox(MESSAGEBOX_ERROR, cstring(title), cstring(message), nil)
