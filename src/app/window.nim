## The window: it shows the picture as large as fits, always 4:3, and tells what the player does.

import std/options
import ../host/[graphics_card, input]
import keyboard, player_action, sdl

type
  GameWindow* = object
    window: ptr Window
    renderer: ptr Renderer
    texture: ptr Texture
    busyCursor: ptr Cursor
    mouse: MouseState
    stick: StickPosition
    pixels: array[pictureWidth * pictureHeight, uint32]
  WindowError* = object of CatchableError

const
  startWidth = 960
  startHeight = 720
  smallestWidth = 320
  smallestHeight = 240

proc check(worked: bool) =
  ## Raise SDL's own message unless something worked.
  if not worked: raise newException(WindowError, $getError())

proc `=copy`(target: var GameWindow; source: GameWindow) {.error.}

proc open*(window: var GameWindow; title: string) =
  ## Show the window, with nothing in it yet.
  check init(initVideo or initGamepad)
  check createWindowAndRenderer(cstring(title), startWidth, startHeight,
                                windowResizable or windowHighPixelDensity,
                                addr window.window, addr window.renderer)
  check setWindowMinimumSize(window.window, smallestWidth, smallestHeight)
  check setRenderLogicalPresentation(window.renderer, pictureWidth, pictureHeight, letterbox)
  discard setRenderVSync(window.renderer, 1) # without it the picture only tears
  window.texture = createTexture(window.renderer, formatXrgb8888, accessStreaming, pictureWidth,
                                 pictureHeight)
  check window.texture != nil
  check setTextureScaleMode(window.texture, pixelArt)
  window.busyCursor = createSystemCursor(waitCursor)
  discard setCursor(window.busyCursor)
  discard hideCursor() # the original draws its own
  check startTextInput(window.window)

proc close*(window: var GameWindow) =
  destroyRenderer(window.renderer) # and its texture
  destroyWindow(window.window)
  sdl.quit()

proc show*(window: var GameWindow; picture: Picture; palette: Palette) =
  ## Show this picture from now on.
  var colors: array[256, uint32]
  for i, color in palette:
    colors[i] = (color.red.uint32 shl 16) or (color.green.uint32 shl 8) or color.blue.uint32
  for i, index in picture: window.pixels[i] = colors[index]
  check updateTexture(window.texture, nil, addr window.pixels, pictureWidth * sizeof(uint32))
  check renderClear(window.renderer)
  check renderTexture(window.renderer, window.texture, nil, nil)
  check renderPresent(window.renderer)

proc showBusy*(window: GameWindow; busy: bool) =
  ## The original's own pointer stands still while it computes, so show another meanwhile.
  discard if busy: showCursor() else: hideCursor()

proc toggleFullscreen*(window: GameWindow) =
  ## Fill the screen, or go back to a window.
  let isFull = (getWindowFlags(window.window) and windowFullscreen) != 0
  check setWindowFullscreen(window.window, not isFull)

proc savePicture*(window: GameWindow; path: string) =
  ## Save what the window shows as a PNG file.
  check renderTexture(window.renderer, window.texture, nil, nil)
  let surface = renderReadPixels(window.renderer, nil)
  check surface != nil
  defer: destroySurface(surface)
  check savePng(surface, cstring(path))

proc moveMouse(window: var GameWindow; x, y: float) =
  ## Remember where the mouse is, on the picture.
  window.mouse.x = clamp(int(x), 0, pictureWidth - 1)
  window.mouse.y = clamp(int(y), 0, pictureHeight - 1)

func toButton(number: uint8): Option[MouseButton] =
  case number
  of buttonLeft: some(leftButton)
  of buttonRight: some(rightButton)
  else: none(MouseButton)

func toAction(event: KeyboardEvent): Option[PlayerAction] =
  ## What a key that is not a character asks for.
  func press(key: SpecialKey): Option[PlayerAction] =
    some(toKey(key))
  let withAlt = (event.`mod` and modifierAlt) != 0
  case event.key
  of keyF11: some(PlayerAction(kind: fullscreenAction))
  of keyF12: some(PlayerAction(kind: savePictureAction))
  of keyReturn: (if withAlt: some(PlayerAction(kind: fullscreenAction)) else: press(enterKey))
  of keyKeypadEnter: press(enterKey)
  of keyEscape: press(escapeKey)
  of keyBackspace: press(backspaceKey)
  else: none(PlayerAction)

func toActions(text: string): seq[PlayerAction] =
  ## The keys for a typed text.
  for character in text:
    let code = character.toKeyCode
    if code.isSome: result.add toKey(code.get)

proc changeButton(window: var GameWindow; event: MouseButtonEvent; isDown: bool) =
  ## Remember that a mouse button went down or came up.
  let button = event.button.toButton
  if button.isNone: return
  if isDown: window.mouse.buttons.incl button.get else: window.mouse.buttons.excl button.get

func toGamepadButton(number: uint8): Option[GamepadButton] =
  case number
  of gamepadSouth: some(padA)
  of gamepadEast: some(padB)
  of gamepadWest: some(padX)
  of gamepadStart: some(padStart)
  of gamepadUp: some(padUp)
  of gamepadDown: some(padDown)
  of gamepadLeft: some(padLeft)
  of gamepadRight: some(padRight)
  else: none(GamepadButton)

func toAction(event: GamepadButtonEvent): Option[PlayerAction] =
  let button = event.button.toGamepadButton
  if button.isNone: none(PlayerAction)
  elif event.down: some(PlayerAction(kind: gamepadPressed, button: button.get))
  else: some(PlayerAction(kind: gamepadReleased, button: button.get))

func moveStick(window: var GameWindow; event: GamepadAxisEvent): Option[PlayerAction] =
  ## Remember where the left stick is.
  let position = event.value.float / int16.high.float
  case event.axis
  of axisLeftX: window.stick.x = position
  of axisLeftY: window.stick.y = position
  else: return none(PlayerAction)
  some(PlayerAction(kind: stickMoved, stick: window.stick))

func toSeq(action: Option[PlayerAction]): seq[PlayerAction] =
  if action.isSome: @[action.get] else: @[]

proc nextActions*(window: var GameWindow): seq[PlayerAction] =
  ## What the player has done since the last time.
  var event: Event
  while pollEvent(addr event):
    discard convertEventToRenderCoordinates(window.renderer, addr event)
    case event.`type`
    of eventQuit: result.add PlayerAction(kind: leaveAction)
    of eventKeyDown: result.add event.key.toAction.toSeq
    of eventTextInput: result.add toActions($event.text.text)
    of eventMouseMotion:
      window.moveMouse(event.motion.x, event.motion.y)
      result.add toMouse(window.mouse)
    of eventMouseButtonDown, eventMouseButtonUp:
      window.moveMouse(event.button.x, event.button.y)
      window.changeButton(event.button, isDown = event.`type` == eventMouseButtonDown)
      result.add toMouse(window.mouse)
    of eventGamepadAdded: discard openGamepad(event.gdevice.which) # or it reports nothing
    of eventGamepadRemoved: result.add PlayerAction(kind: gamepadRemoved)
    of eventGamepadButtonDown, eventGamepadButtonUp: result.add event.gbutton.toAction.toSeq
    of eventGamepadAxisMotion: result.add window.moveStick(event.gaxis).toSeq
    else: discard

proc showProblem*(title, message: string) =
  ## Tell the player what is wrong when there is no window to do it in.
  discard showSimpleMessageBox(messageBoxError, cstring(title), cstring(message), nil)
