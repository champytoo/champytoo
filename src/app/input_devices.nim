## The mouse, the keyboard and the controller: what their events mean for the game.

import std/options
import ../ui/[mouse, pictures]
import keyboard, player_action, sdl

type InputDevices* = object
  mouse: MouseState
  place: tuple[x, y: float] ## of the mouse on the picture, between its pixels too
  stick: StickPosition
  pulled: set[padL2 .. padR2] ## the triggers, which tell how far they are pulled

const (pulledFrom, releasedFrom) = (0.5, 0.3) ## so that one that trembles counts once

proc moveMouse(devices: var InputDevices; x, y: float) =
  ## Remember where the mouse is, on the picture.
  devices.place = (clamp(x, 0, pictureWidth - 1), clamp(y, 0, pictureHeight - 1))
  devices.mouse.x = int(devices.place.x)
  devices.mouse.y = int(devices.place.y)

func toButton(number: uint8): Option[MouseButton] =
  case number
  of BUTTON_LEFT: some(leftButton)
  of BUTTON_RIGHT: some(rightButton)
  else: none(MouseButton)

func toSteeringKey(code: uint32): Option[SteeringKey] =
  case code
  of SDLK_LEFT: some(leftSteers)
  of SDLK_RIGHT: some(rightSteers)
  of SDLK_UP: some(upSteers)
  of SDLK_DOWN: some(downSteers)
  of SDLK_RETURN, SDLK_KP_ENTER: some(enterSteers)
  of SDLK_BACKSPACE: some(backspaceSteers)
  of SDLK_PAGEUP: some(pageUpSteers)
  of SDLK_PAGEDOWN: some(pageDownSteers)
  of SDLK_HOME: some(homeSteers)
  of SDLK_END: some(endSteers)
  of SDLK_DELETE: some(deleteSteers)
  else: none(SteeringKey)

func toAction(event: KeyboardEvent): Option[PlayerAction] =
  ## What a key that is not a character asks for.
  let key = event.key.toSteeringKey
  let withAlt = (event.`mod` and KMOD_ALT) != 0
  if not event.down:
    return key.map(func (key: SteeringKey): PlayerAction =
      PlayerAction(kind: steeringReleased, key: key))
  if event.key == SDLK_RETURN and withAlt: return some(PlayerAction(kind: fullscreenAction))
  if key.isSome:
    return some(PlayerAction(kind: steeringPressed, key: key.get, isRepeated: event.repeat))
  case event.key
  of SDLK_F9: some(PlayerAction(kind: switchPictureAction))
  of SDLK_F11: some(PlayerAction(kind: fullscreenAction))
  of SDLK_F12: some(PlayerAction(kind: savePictureAction))
  of SDLK_ESCAPE: some(toKey(escapeKey))
  else: none(PlayerAction)

func toActions(text: string): seq[PlayerAction] =
  ## The keys for a typed text.
  result = @[]
  for character in text:
    let code = character.toKeyCode
    if code.isSome: result.add toKey(code.get)

proc changeButton(devices: var InputDevices; event: MouseButtonEvent; isDown: bool) =
  ## Remember that a mouse button went down or came up.
  let button = event.button.toButton
  if button.isNone: return
  if isDown: devices.mouse.buttons.incl button.get else: devices.mouse.buttons.excl button.get

func toGamepadButton(number: uint8): Option[GamepadButton] =
  case number
  of uint8(GAMEPAD_BUTTON_SOUTH): some(padA)
  of uint8(GAMEPAD_BUTTON_EAST): some(padB)
  of uint8(GAMEPAD_BUTTON_WEST): some(padX)
  of uint8(GAMEPAD_BUTTON_NORTH): some(padY)
  of uint8(GAMEPAD_BUTTON_START): some(padStart)
  of uint8(GAMEPAD_BUTTON_LEFT_SHOULDER): some(padL1)
  of uint8(GAMEPAD_BUTTON_RIGHT_SHOULDER): some(padR1)
  of uint8(GAMEPAD_BUTTON_DPAD_UP): some(padUp)
  of uint8(GAMEPAD_BUTTON_DPAD_DOWN): some(padDown)
  of uint8(GAMEPAD_BUTTON_DPAD_LEFT): some(padLeft)
  of uint8(GAMEPAD_BUTTON_DPAD_RIGHT): some(padRight)
  else: none(GamepadButton)

func toAction(event: GamepadButtonEvent): Option[PlayerAction] =
  let button = event.button.toGamepadButton
  if button.isNone: none(PlayerAction)
  elif event.down: some(PlayerAction(kind: gamepadPressed, button: button.get))
  else: some(PlayerAction(kind: gamepadReleased, button: button.get))

func pull(devices: var InputDevices; trigger: GamepadButton; far: float): Option[PlayerAction] =
  ## A trigger is a button that goes down when it is pulled far enough.
  if trigger notin devices.pulled and far > pulledFrom:
    devices.pulled.incl trigger
    some(PlayerAction(kind: gamepadPressed, button: trigger))
  elif trigger in devices.pulled and far < releasedFrom:
    devices.pulled.excl trigger
    some(PlayerAction(kind: gamepadReleased, button: trigger))
  else: none(PlayerAction)

func moveAxis(devices: var InputDevices; event: GamepadAxisEvent): Option[PlayerAction] =
  ## Remember where the left stick is, or the triggers.
  let position = event.value.float / int16.high.float
  case event.axis
  of uint8(GAMEPAD_AXIS_LEFTX): devices.stick.x = position
  of uint8(GAMEPAD_AXIS_LEFTY): devices.stick.y = position
  of uint8(GAMEPAD_AXIS_LEFT_TRIGGER): return devices.pull(padL2, position)
  of uint8(GAMEPAD_AXIS_RIGHT_TRIGGER): return devices.pull(padR2, position)
  else: return none(PlayerAction)
  some(PlayerAction(kind: stickMoved, stick: devices.stick))

func toSeq(action: Option[PlayerAction]): seq[PlayerAction] =
  if action.isSome: @[action.get] else: @[]

proc toActions*(devices: var InputDevices; event: Event): seq[PlayerAction] =
  ## What the player asks for with an event, whose places are those on the picture.
  result = @[]
  case event.`type`
  of EVENT_QUIT: result.add PlayerAction(kind: leaveAction)
  of EVENT_KEY_DOWN, EVENT_KEY_UP: result = event.key.toAction.toSeq
  of EVENT_TEXT_INPUT: result = toActions($event.text.text)
  of EVENT_MOUSE_MOTION:
    let before = devices.mouse
    devices.moveMouse(event.motion.x, event.motion.y)
    if devices.mouse != before: result.add toMouse(devices.mouse) # a table that shakes is no move
  of EVENT_MOUSE_BUTTON_DOWN, EVENT_MOUSE_BUTTON_UP:
    devices.moveMouse(event.button.x, event.button.y)
    devices.changeButton(event.button, isDown = event.`type` == EVENT_MOUSE_BUTTON_DOWN)
    result.add toMouse(devices.mouse)
  of EVENT_GAMEPAD_ADDED: discard openGamepad(event.gdevice.which) # or it reports nothing
  of EVENT_GAMEPAD_REMOVED: result.add PlayerAction(kind: gamepadRemoved)
  of EVENT_GAMEPAD_BUTTON_DOWN, EVENT_GAMEPAD_BUTTON_UP: result = event.gbutton.toAction.toSeq
  of EVENT_GAMEPAD_AXIS_MOTION: result = devices.moveAxis(event.gaxis).toSeq
  else: discard

func exactPlace*(devices: InputDevices; mouse: MouseState): tuple[x, y: float] =
  ## Where to show the pointer for a mouse: between the original's pixels, if it is the real one
  ## that is there and not the controller's.
  if (mouse.x, mouse.y) == (devices.mouse.x, devices.mouse.y): devices.place
  else: (mouse.x.float, mouse.y.float)
