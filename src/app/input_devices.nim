## The mouse, the keyboard and the controller: what their events mean for the game.

import std/[math, options, os, unicode]
import ../ui/[controls, pictures, preferences]
import player_input, sdl

type
  MouseTrust = enum
    ## What it means when the system says that the mouse is somewhere else.
    isMoved ## by the player
    hasNewPlace ## The window has changed, so that this is only where the mouse has been.
    mayBeKnocked ## It is only moved by the player if it goes some way.
  InputDevices* = object
    mouse: MouseState
    place: tuple[x, y: float] ## of the mouse on the picture, between its pixels too
    trust: MouseTrust
    restsAt: tuple[x, y: float] ## the place in case it may be knocked
    isAway: bool ## Does the player use another window?
    device*: InputDevice ## which the player has used last
    controller*: ControllerKind ## that is connected, or was used last
    swapsButtons*: bool ## as in a `ControllerLayout`
    swapped: set[uint8] ## the buttons that are held and went down while that was so
    touch*: TouchInput
    finger: Option[(TouchID, FingerID)] ## that is on a touch screen; any others do not count
    isAtEdge: bool ## Did it come down there?
    stick: StickPosition
    holdsSelect, holdsStart: bool
    isSelectAlone: bool ## Has Start not been held since Select went down?
    gamepads: int ## how many there are
    pulled: set[topCommand .. bottomCommand] ## the triggers, which tell how far they are pulled

const
  (pulledFrom, releasedFrom) = (0.5, 0.3) ## so that one that trembles counts once
  leastMove = 8.0 ## of the mouse, when it may be knocked
  nanosecondsInSecond = 1e9
  edge = 0.04 ## of a touch screen, on both sides: there Android has the gesture to go back
  windowChanges = [EVENT_WINDOW_FOCUS_GAINED, EVENT_WINDOW_RESIZED, EVENT_WINDOW_PIXEL_SIZE_CHANGED,
                   EVENT_WINDOW_ENTER_FULLSCREEN, EVENT_WINDOW_LEAVE_FULLSCREEN]
  fingerChanges = [EVENT_FINGER_DOWN, EVENT_FINGER_MOTION, EVENT_FINGER_UP, EVENT_FINGER_CANCELED]

proc moveMouse(devices: var InputDevices; x, y: float) =
  ## Remember where the mouse is, on the picture.
  devices.place = (clamp(x, 0, pictureWidth - 1), clamp(y, 0, pictureHeight - 1))
  devices.mouse.x = int(devices.place.x)
  devices.mouse.y = int(devices.place.y)

proc followMouse(devices: var InputDevices; x, y: float): bool =
  ## Remember where the mouse is now. Has the player moved it? Not when another window is used.
  let before = devices.mouse
  devices.moveMouse(x, y)
  if devices.isAway: return false
  case devices.trust
  of isMoved: devices.mouse != before # a table that shakes is no move
  of hasNewPlace:
    (devices.trust, devices.restsAt) = (mayBeKnocked, devices.place)
    false
  of mayBeKnocked:
    let distance = hypot(devices.place.x - devices.restsAt.x, devices.place.y - devices.restsAt.y)
    if distance >= leastMove: devices.trust = isMoved
    devices.trust == isMoved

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
  of SDLK_BACKSPACE: some(backspaceSteers)
  of SDLK_PAGEUP: some(pageUpSteers)
  of SDLK_PAGEDOWN: some(pageDownSteers)
  of SDLK_HOME: some(homeSteers)
  of SDLK_END: some(endSteers)
  of SDLK_DELETE: some(deleteSteers)
  of SDLK_LCTRL, SDLK_RCTRL: some(ctrlSteers)
  of SDLK_LALT, SDLK_RALT: some(altSteers)
  of SDLK_LSHIFT, SDLK_RSHIFT: some(shiftSteers)
  else: none(SteeringKey)

proc toCharacter(event: KeyboardEvent): Option[PlayerEvent] =
  ## What a key writes, for when the system does not send texts.
  if event.key == SDLK_KP_MULTIPLY: return some(toKey('*'))
  if (event.`mod` and (KMOD_CTRL or KMOD_ALT or KMOD_GUI)) != 0: return none(PlayerEvent)
  let letter = getKeyFromScancode(event.scancode, event.`mod`, false)
  if letter < SDLK_SCANCODE_MASK and Rune(letter).isTypeable: some(toKey(Rune(letter).code))
  else: none(PlayerEvent)

proc toPlayerEvent(event: KeyboardEvent; writes: bool): Option[PlayerEvent] =
  ## What a key asks for. Those that write something only count if the key `writes`, as else the
  ## system sends the text.
  if event.key == SDLK_AC_BACK: # a button or a gesture of Android devices
    return if event.down and not event.repeat: some(toKey(backKey)) else: none(PlayerEvent)
  let key = event.key.toSteeringKey
  let withAlt = (event.`mod` and KMOD_ALT) != 0
  if not event.down:
    if key.isNone: return none(PlayerEvent)
    return some(PlayerEvent(kind: steeringReleased, key: key.get,
                             isLost: getKeyboardFocus() == nil))
  if event.key == SDLK_RETURN and withAlt: return some(fullScreenCommand.begin)
  if key.isSome:
    return some(PlayerEvent(kind: steeringPressed, key: key.get, isRepeated: event.repeat))
  case event.key
  of SDLK_F11: some(fullScreenCommand.begin)
  of SDLK_F12: some(screenshotCommand.begin)
  of SDLK_ESCAPE: some(toKey(escapeKey))
  of SDLK_RETURN, SDLK_KP_ENTER: some(toKey(enterKey))
  elif writes: event.toCharacter
  else: none(PlayerEvent)

func toPlayerEvents(text: string): seq[PlayerEvent] =
  ## The keys for a typed text.
  result = @[]
  for letter in text.runes:
    if letter.isTypeable: result.add toKey(letter.code)

proc toPlayerEvents(devices: var InputDevices; event: MouseButtonEvent): seq[PlayerEvent] =
  ## What a button of the mouse does when it goes down or comes up. Many have one on the side to go
  ## back.
  devices.moveMouse(event.x, event.y)
  devices.trust = isMoved
  let button = event.button.toButton
  if button.isSome:
    if event.down: devices.mouse.buttons.incl button.get else: devices.mouse.buttons.excl button.get
  result = @[toMouse(devices.mouse)]
  if event.down and event.button == BUTTON_X1: result.add toKey(backKey)

func toCommand(number: uint8): Option[Command] =
  case number
  of uint8(GAMEPAD_BUTTON_SOUTH): some(actionCommand)
  of uint8(GAMEPAD_BUTTON_EAST): some(backCommand)
  of uint8(GAMEPAD_BUTTON_WEST): some(alternateCommand)
  of uint8(GAMEPAD_BUTTON_NORTH): some(doneCommand)
  of uint8(GAMEPAD_BUTTON_START): some(mainMenuCommand)
  of uint8(GAMEPAD_BUTTON_LEFT_SHOULDER): some(previousPageCommand)
  of uint8(GAMEPAD_BUTTON_RIGHT_SHOULDER): some(nextPageCommand)
  of uint8(GAMEPAD_BUTTON_DPAD_UP): some(upCommand)
  of uint8(GAMEPAD_BUTTON_DPAD_DOWN): some(downCommand)
  of uint8(GAMEPAD_BUTTON_DPAD_LEFT): some(leftCommand)
  of uint8(GAMEPAD_BUTTON_DPAD_RIGHT): some(rightCommand)
  else: none(Command)

func swap(command: Command): Command =
  ## What a button does when it is swapped with another one.
  case command
  of actionCommand: backCommand
  of backCommand: actionCommand
  of alternateCommand: doneCommand
  of doneCommand: alternateCommand
  else: command

func findCommand(devices: var InputDevices; event: GamepadButtonEvent): Option[Command] =
  ## What a button does. If the player swaps the buttons with one of them, that still ends what it
  ## has begun.
  if event.down and devices.swapsButtons: devices.swapped.incl event.button
  let isSwapped = event.button in devices.swapped
  if not event.down: devices.swapped.excl event.button
  result = event.button.toCommand
  if result.isSome and isSwapped: result = some(result.get.swap)

func toPlayerEvent(devices: var InputDevices; event: GamepadButtonEvent): Option[PlayerEvent] =
  ## Select and Start together end the game. So Select alone only counts when it comes up.
  let (isSelect, isStart) = (event.button == uint8(GAMEPAD_BUTTON_BACK),
                             event.button == uint8(GAMEPAD_BUTTON_START))
  if isSelect: devices.holdsSelect = event.down
  if isStart: devices.holdsStart = event.down
  if isSelect and event.down: devices.isSelectAlone = true
  if devices.holdsStart: devices.isSelectAlone = false
  if event.down and (isSelect and devices.holdsStart or isStart and devices.holdsSelect):
    return some(quitCommand.begin)
  if isSelect and not event.down and devices.isSelectAlone:
    devices.isSelectAlone = false
    return some(speedCommand.begin)
  let command = devices.findCommand(event)
  if command.isNone: none(PlayerEvent)
  elif event.down: some(command.get.begin)
  else: some(command.get.finish)

func pull(devices: var InputDevices; trigger: Command; far: float): Option[PlayerEvent] =
  ## A trigger is a button that goes down when it is pulled far enough.
  if trigger notin devices.pulled and far > pulledFrom:
    devices.pulled.incl trigger
    some(trigger.begin)
  elif trigger in devices.pulled and far < releasedFrom:
    devices.pulled.excl trigger
    some(trigger.finish)
  else: none(PlayerEvent)

func moveAxis(devices: var InputDevices; event: GamepadAxisEvent): Option[PlayerEvent] =
  ## Remember where the left stick is, or the triggers.
  let position = event.value.float / int16.high.float
  case event.axis
  of uint8(GAMEPAD_AXIS_LEFTX): devices.stick.x = position
  of uint8(GAMEPAD_AXIS_LEFTY): devices.stick.y = position
  of uint8(GAMEPAD_AXIS_LEFT_TRIGGER): return devices.pull(topCommand, position)
  of uint8(GAMEPAD_AXIS_RIGHT_TRIGGER): return devices.pull(bottomCommand, position)
  else: return none(PlayerEvent)
  some(PlayerEvent(kind: stickMoved, stick: devices.stick))

func toSeq(event: Option[PlayerEvent]): seq[PlayerEvent] =
  if event.isSome: @[event.get] else: @[]

proc findKind(gamepad: Gamepad): ControllerKind =
  case getGamepadType(gamepad)
  of GAMEPAD_TYPE_XBOX360, GAMEPAD_TYPE_XBOXONE:
    # Steam says that of the buttons of its own handheld, and lets every game know where it is.
    if getEnv("SteamDeck") == "1": steamController else: xboxController
  of GAMEPAD_TYPE_STEAM: steamController
  of GAMEPAD_TYPE_PS3, GAMEPAD_TYPE_PS4, GAMEPAD_TYPE_PS5: playStationController
  of GAMEPAD_TYPE_NINTENDO_SWITCH_PRO, GAMEPAD_TYPE_NINTENDO_SWITCH_JOYCON_LEFT,
     GAMEPAD_TYPE_NINTENDO_SWITCH_JOYCON_RIGHT, GAMEPAD_TYPE_NINTENDO_SWITCH_JOYCON_PAIR:
    nintendoController
  else: otherController

proc isFromScreen(event: Event): bool =
  ## Is it no real keyboard that sends this, but one on a touch screen, or the gesture to go back?
  event.`type` == EVENT_KEY_DOWN and event.key.key == SDLK_AC_BACK or
    screenKeyboardShown(getKeyboardFocus())

proc noteDevice(devices: var InputDevices; event: Event) =
  ## Remember what the player uses. A stick does not count, as it often trembles.
  case event.`type`
  of EVENT_GAMEPAD_BUTTON_DOWN:
    devices.device = controllerDevice
    devices.controller = getGamepadFromID(event.gbutton.which).findKind
  of EVENT_KEY_DOWN, EVENT_TEXT_INPUT:
    if not event.isFromScreen: devices.device = keyboardDevice
  of EVENT_GAMEPAD_REMOVED, EVENT_MOUSE_BUTTON_DOWN, EVENT_MOUSE_WHEEL:
    devices.device = mouseDevice
  else: discard

func usesGamepad*(devices: InputDevices): bool = devices.device == controllerDevice

func usesFinger*(devices: InputDevices): bool = devices.device == touchDevice

func allowsTouch(devices: InputDevices): bool =
  ## Does a touch mean something now? With a controller it does until one of the buttons is pressed.
  ## It is not enough that there is one, as some phones report a controller that nobody can hold.
  case devices.touch
  of touchWithoutController: not devices.usesGamepad
  of alwaysTouch: true
  of neverTouch: false

proc isOnScreen(finger: TouchFingerEvent): bool =
  ## Not on a trackpad, and no mouse or pen either: SDL also reports those as what they are.
  finger.touchID notin [MOUSE_TOUCHID, PEN_TOUCHID] and getTouchDeviceType(finger.touchID) notin
    [TOUCH_DEVICE_INDIRECT_ABSOLUTE, TOUCH_DEVICE_INDIRECT_RELATIVE]

proc beginsTouch*(devices: var InputDevices; event: Event): bool =
  ## Does a finger come down on a touch screen? Then it is followed. Its place here is still the one
  ## on the screen, from 0 to 1.
  if event.`type` != EVENT_FINGER_DOWN or devices.finger.isSome or not event.tfinger.isOnScreen:
    return false
  if not devices.allowsTouch: return false
  devices.finger = some((event.tfinger.touchID, event.tfinger.fingerID))
  devices.isAtEdge = event.tfinger.x < edge or event.tfinger.x > 1 - edge
  devices.device = touchDevice
  true

func followFinger(devices: var InputDevices; event: Event): Option[PlayerEvent] =
  ## What the finger does that came down first.
  let finger = event.tfinger
  if devices.finger != some((finger.touchID, finger.fingerID)): return none(PlayerEvent)
  let isDown = event.`type` in [EVENT_FINGER_DOWN, EVENT_FINGER_MOTION]
  if not isDown: devices.finger = none((TouchID, FingerID))
  some(PlayerEvent(kind: touchEvent, touch: Touch(
    x: int(clamp(finger.x, 0, pictureWidth - 1)), y: int(clamp(finger.y, 0, pictureHeight - 1)),
    isDown: isDown, isAtEdge: devices.isAtEdge, isTaken: event.`type` == EVENT_FINGER_CANCELED)))

func toPlayerEvent(event: MouseWheelEvent): PlayerEvent =
  ## Which way is up is for the player to say in the options of their system.
  PlayerEvent(kind: wheelEvent, roll: Roll(notches: -event.y,
                                           at: event.timestamp.float / nanosecondsInSecond))

proc toPlayerEvents*(devices: var InputDevices; event: Event; keysWrite = false): seq[PlayerEvent] =
  ## What the player asks for with an event, whose places are those on the picture. `keysWrite`
  ## tells that the system sends no texts, so that the keys alone have to do.
  result = @[]
  devices.noteDevice(event)
  case event.`type`
  of EVENT_QUIT: result.add PlayerEvent(kind: windowClosed)
  of EVENT_WINDOW_FOCUS_LOST:
    devices.isAway = true
    devices.finger = none((TouchID, FingerID))
    result.add PlayerEvent(kind: windowLeft)
  of windowChanges:
    if event.`type` == EVENT_WINDOW_FOCUS_GAINED: devices.isAway = false
    devices.trust = hasNewPlace
  of EVENT_KEY_DOWN, EVENT_KEY_UP: result = event.key.toPlayerEvent(keysWrite).toSeq
  of EVENT_TEXT_INPUT: result = toPlayerEvents($event.text.text)
  of EVENT_MOUSE_MOTION:
    if devices.followMouse(event.motion.x, event.motion.y): result.add toMouse(devices.mouse)
  of EVENT_MOUSE_BUTTON_DOWN, EVENT_MOUSE_BUTTON_UP: result = devices.toPlayerEvents(event.button)
  of EVENT_MOUSE_WHEEL: result.add event.wheel.toPlayerEvent
  of fingerChanges: result = devices.followFinger(event).toSeq
  of EVENT_GAMEPAD_ADDED:
    devices.controller = openGamepad(event.gdevice.which).findKind # opened, or it reports nothing
    inc devices.gamepads
  of EVENT_GAMEPAD_REMOVED:
    closeGamepad(getGamepadFromID(event.gdevice.which))
    devices.gamepads = max(0, devices.gamepads - 1)
    (devices.holdsSelect, devices.holdsStart, devices.isSelectAlone) = (false, false, false)
    devices.pulled = {}
    devices.swapped = {}
    devices.stick = (0.0, 0.0)
    result.add PlayerEvent(kind: gamepadRemoved)
  of EVENT_GAMEPAD_BUTTON_DOWN, EVENT_GAMEPAD_BUTTON_UP:
    result = devices.toPlayerEvent(event.gbutton).toSeq
  of EVENT_GAMEPAD_AXIS_MOTION: result = devices.moveAxis(event.gaxis).toSeq
  else: discard

func needGamepads*(devices: InputDevices): bool = devices.gamepads > 0 and not devices.isAway
  ## Do we have to ask again and again what the player does? Controllers do not say so themselves.

func exactPlace*(devices: InputDevices; mouse: MouseState): tuple[x, y: float] =
  ## Where to show the pointer for a mouse: between the original's pixels, if it is the real one
  ## that is there and not the controller's.
  if (mouse.x, mouse.y) == (devices.mouse.x, devices.mouse.y): devices.place
  else: (mouse.x.float, mouse.y.float)
