## The window: it shows the picture as large as fits, always 4:3, with its glow and its fades.

import std/[math, monotimes, options, os, sequtils, times]
import ../ui/[areas, controls, draw_commands, lettering, page, pictures, preferences, typing]
import drawing_board, graphics_programs, input_devices, monitor, painter, player_input, problems
import sdl

# --- Fading ---
# The way from one picture to the next through a dark screen.
#
# The original did that when another photo was behind the next page. It took fifty steps down and
# fifty up, as fast as the computer could, so nobody knows how long it lasted. This is a guess for
# the computers of 1997. The game does not wait for it: what it draws meanwhile comes when the
# screen is dark.

type Fading* = object
  darkness*: float ## from 0 to 1
  waiting: seq[DrawCommand] ## to be painted when it is dark

const fadeTime* = 0.15 ## seconds, down and up again

func isOn*(fading: Fading): bool = fading.darkness > 0 or fading.waiting.len > 0

func isGoingDark(fading: Fading): bool = fading.waiting.len > 0
  ## Is the picture before still shown?

func takeReady*(fading: var Fading; commands: sink seq[DrawCommand]): seq[DrawCommand] =
  ## What of these new commands, and of those from before, can be painted now.
  if fading.waiting.len == 0 and commands.allIt(it.kind != fadeCommand): return commands
  fading.waiting.add commands
  if fading.darkness < 1: return @[]
  result = move fading.waiting

func goOn*(fading: var Fading; seconds: float) =
  ## Let time go by.
  let change = seconds / fadeTime
  fading.darkness = if fading.waiting.len > 0: min(1, fading.darkness + change)
                    else: max(0, fading.darkness - change)

# --- Glow ---
# A glow around what a controller has selected, as its pointer is small.
#
# A dark shadow lies below the light, so that it can be seen on pages of any color.

const
  light = FColor(r: 1, g: 0.84, b: 0.38, a: 0.95)
  shadow = FColor(r: 0, g: 0, b: 0, a: 0.75)
  # How far they reach, in the original's pixels:
  rim = 0.7 ## where the light is still full
  dimWidth = 2.4 ## where it has become dim
  (lightWidth, shadowWidth) = (5.5, 8.0)
  dimness = 0.42 ## what is left of the light there
  steps = 6 ## of each round corner

func outline(area: Area; distance: float): seq[FPoint] =
  ## The way around an area, that far from it, with round corners.
  let (left, top) = (area.x.float, area.y.float)
  let (right, bottom) = (left + area.width.float, top + area.height.float)
  result = @[]
  for i, (x, y) in [(right, bottom), (left, bottom), (left, top), (right, top)]:
    for step in 0 .. steps:
      let angle = (i.float + step / steps) * PI / 2
      result.add FPoint(x: x + distance * cos(angle), y: y + distance * sin(angle))

func faded(color: FColor; rest = 0.0): FColor =
  ## The same color with only a part of its strength.
  FColor(r: color.r, g: color.g, b: color.b, a: color.a * rest)

proc paintBand(renderer: Renderer; area: Area; start, finish: float;
               startColor, finishColor: FColor) =
  ## Paint what lies between two distances from an area.
  var corners: seq[Vertex]
  let (inner, outer) = (area.outline(start), area.outline(finish))
  for i in 0 .. inner.len:
    corners.add Vertex(position: inner[i mod inner.len], color: startColor)
    corners.add Vertex(position: outer[i mod outer.len], color: finishColor)
  var order: seq[cint]
  for i in 0 ..< corners.len - 2: order.add [cint(i), cint(i + 1), cint(i + 2)]
  ensure renderGeometry(renderer, nil, addr corners[0], cint(corners.len), addr order[0],
                        cint(order.len))

proc paintGlow(renderer: Renderer; area: Area) =
  ## Paint it in the window, at a place of the original's picture. The area itself stays as it is.
  ## The light fades quickly at first and then slowly, as real light does.
  let dimLight = light.faded(dimness)
  ensure setRenderDrawBlendMode(renderer, BLENDMODE_BLEND)
  renderer.paintBand(area, rim, shadowWidth, shadow, shadow.faded)
  renderer.paintBand(area, 0, rim, light, light)
  renderer.paintBand(area, rim, dimWidth, light, dimLight)
  renderer.paintBand(area, dimWidth, lightWidth, dimLight, light.faded)
  ensure setRenderDrawBlendMode(renderer, BLENDMODE_NONE)

# --- Window ---
# It shows what the painter paints, as it is or as on a monitor of the time.

type
  GameWindow* = object
    window: Window
    renderer: Renderer
    devices: InputDevices
    painter: Painter
    lettering: Lettering ## for what the window has to say itself
    note: seq[DrawCommand] ## which lies on the picture
    noteLeft: float ## seconds until it goes
    page: seq[DrawCommand] ## what was painted since the page began, to paint it in another size
    shrinker: Shrinker ## of what is painted, to the size of the window
    monitor: Monitor
    surroundings: Surroundings
    crtEffects: CrtEffects ## With any of them the monitor shows the picture.
    isAmbient: bool ## Are there colors around the picture, rather than black?
    pointer: Option[MouseState] ## none if nobody needs it
    pointerLook: PointerLook
    selected: Option[Area] ## what glows
    fading: Fading
    place: Area ## on the desktop, when it last did not fill the screen
    fillsScreen: bool
    asksForTexts: bool ## Is the system to send what the player types?
    hasNews: bool ## since the window was last drawn
    settlesAt: MonoTime ## until when it is drawn again and again

const
  (startWidth, startHeight) = (960.0, 720.0)
  mostOfScreen = 0.9 ## that a new window takes, so that its title bar has room too
  smallestWidth = 320
  smallestHeight = 240
  smallScreen = 960 ## pixels: a window on a screen that is no higher would waste room
  noteTime = 5.0 ## seconds

type Pace* = enum
  ## How soon the window looks again if nothing happens. The player and the game wake it before.
  asleep, computes, moves

const patience: array[Pace, int32] = [250, 10, 5] ## milliseconds
const gamepadPatience = 16'i32 ## to look at the controllers, as often as most screens change

proc `=copy`(target: var GameWindow; source: GameWindow) {.error.}

proc fitPicture(renderer: Renderer) =
  ## Whatever is drawn in the window has places on the picture, which is as large as fits.
  ensure setRenderLogicalPresentation(renderer, pictureWidth, pictureHeight,
                                      LOGICAL_PRESENTATION_LETTERBOX)

func contains(screen, place: Area): bool =
  place.x >= screen.x and place.x + place.width <= screen.x + screen.width and
    place.y >= screen.y and place.y + place.height <= screen.y + screen.height

func placeWindow*(kept: Option[Area]; screens: seq[Area]; scale: float): Area =
  ## Where a window opens on the desktop. It comes back to where it was, if it is still all on one
  ## of the screens, or else to the middle of the first one. The `scale` is by how much the player
  ## has the system enlarge everything.
  let screen = screens[0]
  var (width, height) = (startWidth * scale, startHeight * scale)
  if kept.isSome:
    if screens.anyIt(kept.get in it): return kept.get
    (width, height) = (kept.get.width.float, kept.get.height.float)
  let part = min([1.0, mostOfScreen * screen.width.float / width,
                  mostOfScreen * screen.height.float / height])
  let size = (width: int(width * part), height: int(height * part))
  area(screen.x + (screen.width - size.width) div 2, screen.y + (screen.height - size.height) div 2,
       size.width, size.height)

proc listScreens(): seq[Area] =
  ## The room for windows on each screen, the main one first.
  result = @[]
  var count: cint
  let displays = getDisplays(count)
  defer: sdlFree(displays)
  for i in 0 ..< count:
    var bounds: Rect
    if not getDisplayUsableBounds(displays[i], bounds): continue
    let screen = area(bounds.x, bounds.y, bounds.w, bounds.h)
    if displays[i] == getPrimaryDisplay(): result.insert screen else: result.add screen
  if result.len == 0: result.add area(0, 0, int(startWidth), int(startHeight))

proc notePlace(window: var GameWindow) =
  ## Remember where the window is, unless it only has the place that the system gave it.
  const others = WINDOW_FULLSCREEN or WINDOW_MAXIMIZED or WINDOW_MINIMIZED
  if window.fillsScreen or (getWindowFlags(window.window) and others) != 0: return
  var x, y, width, height: cint
  if getWindowPosition(window.window, x, y) and getWindowSize(window.window, width, height):
    window.place = area(x, y, width, height)

proc openRenderer(window: var GameWindow; title: string; kept: Option[Area]) =
  ## Show an empty window that can be drawn in.
  introduce()
  # Else SDL looks at a controller a thousand times a second while it waits.
  discard setHint(HINT_AUTO_UPDATE_JOYSTICKS, "0")
  discard setHint(HINT_TOUCH_MOUSE_EVENTS, "0") # a finger can do more than a mouse
  ensure init(INIT_VIDEO or INIT_GAMEPAD)
  window.place = placeWindow(kept, listScreens(), getDisplayContentScale(getPrimaryDisplay()))
  let shape = when defined(android): WINDOW_FULLSCREEN else: WINDOW_RESIZABLE or WINDOW_HIDDEN
  window.window = createWindow(cstring(title), cint(window.place.width), cint(window.place.height),
                               shape or WINDOW_HIGH_PIXEL_DENSITY)
  ensure window.window != nil
  discard setWindowPosition(window.window, cint(window.place.x), cint(window.place.y))
  discard showWindow(window.window)
  window.window.showIcon
  window.renderer = window.window.newProgramRenderer
  discard setWindowMinimumSize(window.window, smallestWidth, smallestHeight) # not on Android
  const shapeOfPicture = pictureWidth / pictureHeight
  discard setWindowAspectRatio(window.window, shapeOfPicture, shapeOfPicture)
  window.renderer.fitPicture
  discard setRenderVSync(window.renderer, 1) # without it the picture only tears

proc size(window: GameWindow): WindowSize =
  ## In its own pixels.
  var width, height: cint
  ensure getRenderOutputSize(window.renderer, width, height)
  (width.int, height.int)

proc noteShape(window: GameWindow) =
  ## Let reports of problems say what is drawn with, and how large the window is.
  let (width, height) = window.size
  var shape = $width & "x" & $height & ", " & $getRendererName(window.renderer)
  let device = getGPURendererDevice(window.renderer)
  if device != nil:
    let properties = getGPUDeviceProperties(device)
    for name in [PROP_GPU_DEVICE_DRIVER_NAME_STRING, PROP_GPU_DEVICE_NAME_STRING,
                 PROP_GPU_DEVICE_DRIVER_INFO_STRING, PROP_GPU_DEVICE_DRIVER_VERSION_STRING]:
      let value = $getStringProperty(properties, cstring(name), "")
      if value != "": shape.add ", " & value
  noteFact(windowFact, shape)

func canShowCrt(window: GameWindow): bool = window.monitor.works
  ## Does the graphics card support the effects?

func isOnMonitor(window: GameWindow): bool =
  window.crtEffects != noEffects and window.canShowCrt

func isWholePage(command: DrawCommand): bool =
  ## Does a page begin with this? Each has a photo behind it.
  command.kind == pictureCommand and command.isPhoto and command.canvas == hiddenPage and
    command.picture.area == wholePage

func remember(page: var seq[DrawCommand]; commands: seq[DrawCommand]) =
  ## Add what is painted now. When a new page begins, only the colors and the pointer remain.
  for command in commands:
    if command.isWholePage:
      var kept: array[DrawCommandKind, Option[DrawCommand]]
      for before in page:
        if before.kind in {paletteCommand, pointerShapeCommand}: kept[before.kind] = some(before)
      page = @[]
      for before in kept:
        if before.isSome: page.add before.get
    page.add command

proc bestScale(window: GameWindow): int =
  ## How many pixels to paint for each of the original's. The shrinker makes the picture smaller if
  ## there is no room for all of them.
  max(1, ceil(window.size.fittingScale).int)

proc refresh*(window: var GameWindow)

proc drawWhileResized(window: pointer; event: ptr Event): bool {.cdecl.} =
  ## As long as the player holds an edge of the window, a Mac and Windows do not let the program go
  ## on. They only ask for this, from within SDL, where no error may leave it.
  const isHeld = 1
  if event.`type` == EVENT_WINDOW_EXPOSED and event.window.data1 == isHeld:
    let window = cast[ptr GameWindow](window)
    window.hasNews = true
    try: window[].refresh
    except SdlError: discard # it is drawn again afterwards
  true

proc open*(window: var GameWindow; title: string; fonts: GameFonts; kept = none(Area)) =
  ## Show the window, with nothing in it yet, where it was `kept` the last time.
  window.openRenderer(title, kept)
  window.noteShape
  window.lettering = fonts.measure
  window.painter = newPainter(window.renderer, fonts, window.bestScale)
  window.shrinker = newShrinker(window.renderer)
  window.monitor = newMonitor(window.renderer)
  window.surroundings = newSurroundings(window.renderer)
  discard hideCursor() # the painter has another one
  discard addEventWatch(drawWhileResized, addr window)

proc close*(window: var GameWindow) =
  removeEventWatch(drawWhileResized, addr window)
  window.shrinker.close
  window.monitor.close
  destroyRenderer(window.renderer) # and its textures
  destroyWindow(window.window)
  sdl.quit()

proc paint*(window: var GameWindow; commands: seq[DrawCommand]) =
  ## Paint what the game has drawn, or keep it until the screen is dark.
  let commands = window.fading.takeReady(commands)
  if commands.len == 0: return
  window.page.remember(commands)
  window.painter.paint(commands)
  window.hasNews = true

proc showNote*(window: var GameWindow; text: string; short = text) =
  ## Show a text for a while in the upper right corner, whatever the game shows meanwhile. If it is
  ## wider than the picture, the `short` one is shown.
  var page = newPage(window.lettering)
  let fits = window.lettering.fitNote(text, noteRight, 0, toLeft = true).x >= noteLeft
  page.addNote(noteRight, 0, if fits: text else: short, toLeft = true)
  window.note = page.strokes.mapIt(it.toCommand(PixelPicture()))
  window.noteLeft = noteTime
  window.hasNews = true

proc hideNote*(window: var GameWindow) =
  window.note = @[]
  window.hasNews = true

proc letPass*(window: var GameWindow; seconds: float) =
  ## Go on with what changes by itself.
  window.noteLeft -= seconds
  if window.note.len > 0 and window.noteLeft <= 0: window.hideNote
  if not window.fading.isOn: return
  window.fading.goOn(seconds)
  window.hasNews = true

func fulfill*(window: var GameWindow; wishes: WindowWishes) =
  ## Do from now on what the player wants, as far as the device can.
  (window.devices.swapsButtons, window.devices.touch) = (wishes.swapsButtons, wishes.touch)
  if (wishes.crtEffects, wishes.isAmbient) == (window.crtEffects, window.isAmbient): return
  (window.crtEffects, window.isAmbient) = (wishes.crtEffects, wishes.isAmbient)
  window.hasNews = true

proc showPointer*(window: var GameWindow; mouse: Option[MouseState]; busy: bool) =
  ## Show the pointer there, or none at all. It is a football while the game computes.
  let look = if busy: football else: arrow
  if (mouse, look) == (window.pointer, window.pointerLook): return
  (window.pointer, window.pointerLook) = (mouse, look)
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

proc drawPicture(window: GameWindow; picture: Texture) =
  ## Draw the picture with all that lies on it.
  window.shrinker.draw(picture)
  if window.selected.isSome and not window.fading.isGoingDark:
    window.renderer.paintGlow(window.selected.get)
  if window.pointer.isSome:
    let (x, y) = window.devices.exactPlace(window.pointer.get)
    window.painter.drawPointer(window.pointerLook, x, y)
  window.renderer.darken(window.fading.darkness)

proc drawEmpty(window: GameWindow) =
  ## Draw what is around the picture. All places are those of the window then.
  window.renderer.clear
  ensure setRenderLogicalPresentation(window.renderer, 0, 0, LOGICAL_PRESENTATION_DISABLED)
  let place = window.size.areaOnMonitor
  if window.isAmbient and (place.width, place.height) != window.size:
    window.surroundings.draw(window.painter.screen, window.size, 1 - window.fading.darkness)

proc draw(window: var GameWindow) =
  ## Draw what the window shows, behind the scenes.
  window.painter.useScale(window.bestScale, window.page)
  let picture = if window.note.len == 0: window.painter.screen
                else: window.painter.screenWith(window.note)
  if not window.isOnMonitor:
    window.drawEmpty
    window.renderer.fitPicture
    window.drawPicture(picture)
    return
  window.monitor.begin(window.size)
  window.renderer.clear
  window.drawPicture(picture)
  window.monitor.finish
  window.drawEmpty
  window.monitor.show(window.size, window.crtEffects, getWindowDisplayScale(window.window))
  window.renderer.fitPicture

proc refresh*(window: var GameWindow) =
  ## Show what is new, if anything is.
  if not window.hasNews and getMonoTime() >= window.settlesAt: return
  window.hasNews = false
  window.draw
  ensure renderPresent(window.renderer)

proc canLeaveScreen*(): bool =
  ## Can the game have a window? On Android, and in the Gaming Mode of a Steam Deck, it always fills
  ## the screen.
  not defined(android) and getEnv("XDG_CURRENT_DESKTOP") != "gamescope"

proc fillScreen*(window: var GameWindow; fills: bool) =
  ## Fill the screen, or go back to a window. Not every system lets it: then all stays as it is.
  if (fills or canLeaveScreen()) and setWindowFullscreen(window.window, fills):
    window.fillsScreen = fills

func settings*(window: GameWindow): WindowSettings =
  ## What to open it with the next time.
  WindowSettings(place: window.place, fillsScreen: window.fillsScreen)

proc letDim*(window: GameWindow; mayDim: bool) =
  ## Let the system dim the screen and switch it off, as it does when nobody uses the computer.
  if mayDim == screenSaverEnabled(): return
  discard if mayDim: enableScreenSaver() else: disableScreenSaver() # not every system can

proc screenSize(window: GameWindow): Option[WindowSize] =
  ## In its own pixels, if the system knows it.
  let mode = getDesktopDisplayMode(getDisplayForWindow(window.window))
  if mode == nil: return none(WindowSize)
  func toPixels(length: cint): int = int(round(length.float * mode.pixel_density))
  some((toPixels(mode.w), toPixels(mode.h)))

proc state*(window: GameWindow): WindowState =
  let screen = window.screenSize
  WindowState(fillsScreen: window.fillsScreen, canLeaveScreen: canLeaveScreen(),
              canShowCrt: window.canShowCrt, isSoftScreen: screen.isSome and screen.get.isSoft,
              device: window.devices.device, controller: window.devices.controller)

proc isOnSmallScreen*(window: GameWindow): bool =
  ## Is the screen that of a handheld or the like? The picture should fill it. In a window each of
  ## the original's pixels would also take one and a bit of such a screen, and small letters would
  ## get gray edges.
  let screen = window.screenSize
  screen.isSome and min(screen.get.width, screen.get.height) <= smallScreen

proc savePicture*(window: var GameWindow; path: string) =
  ## Save what the window shows as a PNG file.
  window.draw
  let surface = renderReadPixels(window.renderer, nil)
  ensure surface != nil
  defer: destroySurface(surface)
  ensure savePNG(surface, cstring(path))

proc askForTexts(window: GameWindow) =
  ## Let the system send texts from now on. When it shows a keyboard on the screen, it moves the
  ## picture up so that this does not cover what is typed.
  when defined(android): # Other systems know themselves when there is no other keyboard.
    discard setHint(HINT_ENABLE_SCREEN_KEYBOARD, if window.devices.usesFinger: cstring"1"
                                                  else: cstring"0")
  var left, top, right, bottom: cfloat
  discard renderCoordinatesToWindow(window.renderer, cfloat(typedArea.x), cfloat(typedArea.y),
                                    left, top)
  discard renderCoordinatesToWindow(window.renderer, cfloat(typedArea.x + typedArea.width),
                                    cfloat(typedArea.y + typedArea.height), right, bottom)
  var place = Rect(x: cint(left), y: cint(top), w: cint(right - left), h: cint(bottom - top))
  discard setTextInputArea(window.window, addr place, 0)
  ensure startTextInput(window.window)

proc letType*(window: var GameWindow; isTyping: bool) =
  ## Ask the system for texts only while the player types one. It may show a keyboard on the screen
  ## then, which nobody needs who chooses the letters with a controller. The player can send it
  ## away, and a touch brings it back.
  let needsTexts = isTyping and not window.devices.usesGamepad
  if needsTexts == window.asksForTexts: return
  if needsTexts: window.askForTexts else: ensure stopTextInput(window.window)
  window.asksForTexts = needsTexts

proc wakeWindow*() {.nimcall, gcsafe, raises: [].} =
  ## End its waiting. Any thread can do that.
  var event: Event
  event.`type` = EVENT_USER
  discard pushEvent(event)

proc follow(window: var GameWindow; event: Event) =
  ## Notice what the player does with the window by the means of the system.
  # When somebody comes back to the game on Android, nothing can be drawn at once.
  window.settlesAt = getMonoTime() + initDuration(seconds = 1)
  case event.`type`
  of EVENT_WINDOW_ENTER_FULLSCREEN: window.fillsScreen = true
  of EVENT_WINDOW_LEAVE_FULLSCREEN: window.fillsScreen = false
  of EVENT_WINDOW_MOVED, EVENT_WINDOW_RESIZED: window.notePlace
  of EVENT_WINDOW_PIXEL_SIZE_CHANGED: window.noteShape
  else: discard

proc isChanging(window: GameWindow): bool =
  ## Does what it shows change by itself?
  window.hasNews or window.fading.isOn or getMonoTime() < window.settlesAt

proc nextEvents*(window: var GameWindow; pace = moves): seq[PlayerEvent] =
  ## What the player has done since the last time. Waits a while if that is nothing.
  updateGamepads()
  var time = patience[if window.isChanging: moves else: pace]
  if window.devices.needGamepads: time = min(time, gamepadPatience)
  var event: Event
  let keysWrite = not textInputActive(window.window)
  var isThere = waitEventTimeout(event, time)
  result = @[]
  while isThere:
    if event.`type` in EVENT_WINDOW_FIRST .. EVENT_WINDOW_LAST: window.follow(event)
    if window.devices.beginsTouch(event):
      window.asksForTexts = textInputActive(window.window)
    discard convertEventToRenderCoordinates(window.renderer, event) # to places on the picture
    let events = window.devices.toPlayerEvents(event, keysWrite)
    if event.`type` == EVENT_MOUSE_MOTION: window.hasNews = true # also between two pixels
    result.add events
    isThere = pollEvent(event)
