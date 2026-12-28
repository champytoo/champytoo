## Playing with a game controller.
##
## The directions jump from control to control and the left stick moves the pointer freely. A and X
## are the mouse buttons, so holding A while moving drags. B and Start press the screen's Done, or
## click where nothing can be chosen, as on the logos.
## While a text is typed, up and down change its last letter, right adds one, left takes one away, A
## accepts the text and B gives up.

import std/[math, options, strutils]
import ../ui/[controls, mouse, pictures, typing]
import keyboard, letters, navigation, player_action

type
  Screen* = object
    ## What the controller works with.
    controls*: seq[Control]
    mouse*: MouseState
    typing*: Typing
  Controller* = object
    held: Option[Direction]
    repeatIn: float ## seconds until a held direction repeats
    stick: StickPosition
    unmoved: tuple[x, y: float] ## parts of a pixel that the stick has still to move the pointer
    typesCapitals: bool

const
  doneControl = 99
  firstRepeat = 0.35 ## seconds that a direction is held before it repeats
  nextRepeat = 0.09
  deadZone = 0.2 ## a stick that far from its middle still rests
  stickSpeed = 500.0 ## pixels of the picture a second, with the stick all the way

func pointAt(screen: Screen; control: Control): MouseState =
  let (x, y) = control.middle
  MouseState(x: x, y: y, buttons: screen.mouse.buttons)

func click(mouse: MouseState): seq[PlayerAction] =
  ## Press and release the left button there.
  @[toMouse(MouseState(x: mouse.x, y: mouse.y, buttons: mouse.buttons + {leftButton})),
    toMouse(MouseState(x: mouse.x, y: mouse.y, buttons: mouse.buttons - {leftButton}))]

func setButton(screen: Screen; button: MouseButton; isDown: bool): seq[PlayerAction] =
  var mouse = screen.mouse
  if isDown: mouse.buttons.incl button else: mouse.buttons.excl button
  @[toMouse(mouse)]

func replaceLetter(controller: var Controller; last: Option[char]; step: int): seq[PlayerAction] =
  ## Put another letter in the place of the last one, with the same case.
  if last.isNone:
    controller.typesCapitals = true
    return @[toKey(uint16(firstLetter(step, capital = true)))]
  if last.get.isAlphaAscii: controller.typesCapitals = last.get.isUpperAscii
  let next = nextLetter(last.get, step, controller.typesCapitals)
  @[toKey(backspaceKey), toKey(uint16(next))]

func addLetter(controller: var Controller; last: Option[char]): seq[PlayerAction] =
  ## Add a letter, a capital at the start of a word.
  controller.typesCapitals = last.isNone or last.get == ' '
  @[toKey(uint16(firstLetter(1, controller.typesCapitals)))]

func go(controller: var Controller; screen: Screen; direction: Direction): seq[PlayerAction] =
  ## Do what a direction means now.
  if screen.typing.isTyping:
    let last = screen.typing.lastLetter
    return case direction
      of up: controller.replaceLetter(last, 1)
      of down: controller.replaceLetter(last, -1)
      of toLeft: @[toKey(backspaceKey)]
      of toRight: controller.addLetter(last)
  let next = findNext(screen.controls, screen.mouse.x, screen.mouse.y, direction)
  if next.isSome: @[toMouse(screen.pointAt(next.get))] else: @[]

func finish(screen: Screen): seq[PlayerAction] =
  ## Press the screen's Done, if it has one. A screen without any control is left with a click.
  if screen.controls.len == 0: return click(screen.mouse)
  for control in screen.controls:
    if control.number == doneControl:
      let mouse = screen.pointAt(control)
      return @[toMouse(mouse)] & click(mouse)
  @[]

func toDirection(button: GamepadButton): Option[Direction] =
  case button
  of padLeft: some(toLeft)
  of padRight: some(toRight)
  of padUp: some(up)
  of padDown: some(down)
  of padA, padB, padX, padStart: none(Direction)

func press*(controller: var Controller; screen: Screen; button: GamepadButton): seq[PlayerAction] =
  ## What a button that went down does.
  let isTyping = screen.typing.isTyping
  case button
  of padLeft, padRight, padUp, padDown:
    controller.held = button.toDirection
    controller.repeatIn = firstRepeat
    controller.go(screen, controller.held.get)
  of padA: (if isTyping: @[toKey(enterKey)] else: screen.setButton(leftButton, isDown = true))
  of padX: screen.setButton(rightButton, isDown = true)
  of padB: (if isTyping: @[toKey(escapeKey)] else: screen.finish)
  of padStart: (if isTyping: @[toKey(enterKey)] else: screen.finish)

func release*(controller: var Controller; screen: Screen;
              button: GamepadButton): seq[PlayerAction] =
  ## What a button that came up does.
  case button
  of padLeft, padRight, padUp, padDown:
    if controller.held == button.toDirection: controller.held = none(Direction)
    @[]
  of padA: screen.setButton(leftButton, isDown = false)
  of padX: screen.setButton(rightButton, isDown = false)
  of padB, padStart: @[]

func isPlayedWith*(before: bool; actions: seq[PlayerAction]): bool =
  ## Does the player use the controller, after they have done this? A stick that only trembles does
  ## not count.
  result = before
  for action in actions:
    case action.kind
    of gamepadPressed: result = true
    of stickMoved:
      if hypot(action.stick.x, action.stick.y) > deadZone: result = true
    of mouseAction, gamepadRemoved: result = false
    of keyAction, gamepadReleased, fullscreenAction, switchPictureAction, savePictureAction,
       leaveAction: discard

func moveStick*(controller: var Controller; position: StickPosition) =
  controller.stick = position

func letGo*(controller: var Controller; screen: Screen): seq[PlayerAction] =
  ## The controller is gone: nothing is held any more.
  controller = Controller()
  @[toMouse(MouseState(x: screen.mouse.x, y: screen.mouse.y))]

func followStick(controller: var Controller; screen: Screen; seconds: float): seq[PlayerAction] =
  ## Move the pointer the way the stick points, faster the further it is pushed.
  let push = min(1.0, hypot(controller.stick.x, controller.stick.y))
  if push <= deadZone: return
  let distance = stickSpeed * push * seconds
  let x = controller.unmoved.x + controller.stick.x * distance
  let y = controller.unmoved.y + controller.stick.y * distance
  controller.unmoved = (x - trunc(x), y - trunc(y))
  var mouse = screen.mouse
  mouse.x = clamp(mouse.x + int(x), 0, pictureWidth - 1)
  mouse.y = clamp(mouse.y + int(y), 0, pictureHeight - 1)
  if mouse == screen.mouse: @[] else: @[toMouse(mouse)]

func update*(controller: var Controller; screen: Screen; seconds: float): seq[PlayerAction] =
  ## What happens by itself when `seconds` have gone by.
  result = controller.followStick(screen, seconds)
  if controller.held.isNone: return
  controller.repeatIn -= seconds
  if controller.repeatIn <= 0:
    controller.repeatIn = nextRepeat
    result.add controller.go(screen, controller.held.get)
