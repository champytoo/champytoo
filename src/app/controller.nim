## Playing without a mouse: what the commands of the player do to the pointer, to buttons and keys.
##
## A controller has a button for each command, and `steering.nim` tells which keys stand for them.
## The left stick moves the pointer freely, and the directions jump from control to control. The
## action command is the left mouse button and the alternate command the right one. So something is
## dragged when the pointer moves before the action command ends. When the page is turned, the same
## row stays selected. At an end with nothing beyond it, the directions go to the other end.
##
## With the directions something is always selected: what the pointer is on, or else what is nearest
## to it. On a new screen the pointer goes to the place to begin at, which `visits.nim` finds. It
## never jumps for a player who has moved it with the stick last.
##
## While a text is typed, up and down change its last letter, right adds one, left takes one away,
## the action command and Done accept the text and to go back gives up.

import std/[math, options, strutils]
import ../ui/[controls, mouse, pictures, typing]
import keyboard, letters, navigation, player_event, visits

type
  Screen* = object
    ## What the controller works with.
    page*: ShownPage
    mouse*: MouseState
    typing*: Typing
  Controller* = object
    held: Option[Direction]
    repeatIn: float ## seconds until a held direction repeats
    stick: StickPosition
    movesFreely: bool ## the stick was used last, and not a direction
    unmoved: tuple[x, y: float] ## parts of a pixel that the stick has still to move the pointer
    typesCapitals: bool
    visits: Visits
    turned: TurnedPage
  TurnedPage = object
    ## The page before L1 or R1 was pressed.
    isLeft: bool ## The next new page is the one that it was turned to.
    selected: Option[Control]
    pointer: Place ## Where that is on the page now. It is still selected if the pointer is there.

const
  firstRepeat = 0.35 ## seconds that a direction is held before it repeats
  nextRepeat = 0.09
  deadZone = 0.2 ## a stick that far from its middle still rests
  stickSpeed = 500.0 ## pixels of the picture a second, with the stick all the way

func controls(screen: Screen): seq[Control] = screen.page.controls

func pointAt(screen: Screen; control: Control): MouseState =
  let (x, y) = control.middle
  MouseState(x: x, y: y, buttons: screen.mouse.buttons)

func click(mouse: MouseState): seq[PlayerEvent] =
  ## Press and release the left button there.
  @[toMouse(MouseState(x: mouse.x, y: mouse.y, buttons: mouse.buttons + {leftButton})),
    toMouse(MouseState(x: mouse.x, y: mouse.y, buttons: mouse.buttons - {leftButton}))]

func findSelected*(controller: Controller; screen: Screen): Option[Control] =
  ## What a press of A counts for. While a text is typed that is no control.
  let (x, y) = (screen.mouse.x, screen.mouse.y)
  if screen.typing.isTyping: none(Control)
  elif controller.movesFreely: screen.controls.findAt(x, y)
  else: screen.controls.findNearest(x, y)

func settle(controller: Controller; screen: Screen): seq[PlayerEvent] =
  ## Move the pointer to what is selected, if it is not there.
  let selected = controller.findSelected(screen)
  if selected.isNone or screen.controls.findAt(screen.mouse.x, screen.mouse.y).isSome: @[]
  else: @[toMouse(screen.pointAt(selected.get))]

func pressDown(controller: Controller; screen: Screen; button: MouseButton): seq[PlayerEvent] =
  ## Press a mouse button on what is selected.
  result = controller.settle(screen)
  var mouse = if result.len > 0: result[^1].mouse else: screen.mouse
  mouse.buttons.incl button
  result.add toMouse(mouse)

func comeUp(screen: Screen; button: MouseButton): seq[PlayerEvent] =
  var mouse = screen.mouse
  mouse.buttons.excl button
  @[toMouse(mouse)]

func replaceLetter(controller: var Controller; last: Option[char]; step: int): seq[PlayerEvent] =
  ## Put another letter in the place of the last one, with the same case.
  if last.isNone:
    controller.typesCapitals = true
    return @[toKey(uint16(firstLetter(step, capital = true)))]
  if last.get.isAlphaAscii: controller.typesCapitals = last.get.isUpperAscii
  let next = nextLetter(last.get, step, controller.typesCapitals)
  @[toKey(backspaceKey), toKey(uint16(next))]

func addLetter(controller: var Controller; last: Option[char]): seq[PlayerEvent] =
  ## Add a letter, a capital at the start of a word.
  controller.typesCapitals = last.isNone or last.get == ' '
  @[toKey(uint16(firstLetter(1, controller.typesCapitals)))]

func findNext(screen: Screen; direction: Direction): Option[Control] =
  ## What a direction leads to.
  let here = screen.controls.findAt(screen.mouse.x, screen.mouse.y)
  if here.isSome and screen.controls.isInList(here.get):
    some(screen.controls.findNextInList(here.get, direction))
  else: screen.controls.findNext(here.get(Control(x: screen.mouse.x, y: screen.mouse.y)), direction)

func go(controller: var Controller; screen: Screen; direction: Direction): seq[PlayerEvent] =
  ## Do what a direction means now.
  if screen.typing.isTyping:
    let last = screen.typing.lastLetter
    return case direction
      of up: controller.replaceLetter(last, 1)
      of down: controller.replaceLetter(last, -1)
      of toLeft: @[toKey(backspaceKey)]
      of toRight: controller.addLetter(last)
  let next = screen.findNext(direction)
  if next.isSome: @[toMouse(screen.pointAt(next.get))] else: @[]

func turnPage(controller: var Controller; screen: Screen; turning: Turning): seq[PlayerEvent] =
  ## Click the button that turns the pages, if there is one, and let the pointer be where it was.
  if screen.typing.isTyping or screen.mouse.buttons != {}: return @[]
  for control in screen.controls:
    if control.turning == some(turning):
      let pointer = (screen.mouse.x, screen.mouse.y)
      if controller.turned.selected.isNone or controller.turned.pointer != pointer:
        controller.turned.selected = controller.findSelected(screen)
        controller.turned.pointer = pointer
      controller.turned.isLeft = true
      let mouse = screen.pointAt(control)
      return @[toMouse(mouse)] & click(mouse) & toMouse(screen.mouse)
  @[]

func goToEnd(controller: Controller; screen: Screen; direction: Direction): seq[PlayerEvent] =
  ## Go to the top or the bottom of the column that is selected.
  let selected = controller.findSelected(screen)
  if selected.isNone: @[]
  else: @[toMouse(screen.pointAt(screen.controls.findEnd(selected.get, direction)))]

func toDirection(command: Command): Option[Direction] =
  case command
  of leftCommand: some(toLeft)
  of rightCommand: some(toRight)
  of upCommand: some(up)
  of downCommand: some(down)
  else: none(Direction)

func press*(controller: var Controller; screen: Screen; command: Command): seq[PlayerEvent] =
  ## What a command does when it begins.
  let isTyping = screen.typing.isTyping
  controller.turned.isLeft = false
  case command
  of leftCommand, rightCommand, upCommand, downCommand:
    controller.held = command.toDirection
    controller.movesFreely = false
    controller.repeatIn = firstRepeat
    controller.go(screen, controller.held.get)
  of actionCommand: (if isTyping: @[toKey(enterKey)] else: controller.pressDown(screen, leftButton))
  of alternateCommand: controller.pressDown(screen, rightButton)
  of doneCommand: @[toKey(enterKey)]
  of speedCommand: @[toKey(uint16(' '))]
  of previousPageCommand: controller.turnPage(screen, backward)
  of nextPageCommand: controller.turnPage(screen, onward)
  of topCommand: controller.goToEnd(screen, up)
  of bottomCommand: controller.goToEnd(screen, down)
  of backCommand: @[toKey(backKey)]
  of mainMenuCommand: @[toKey(if isTyping: enterKey else: escapeKey)]
  of quitCommand, fullScreenCommand, pictureCommand, screenshotCommand: @[] # for the window

func release*(controller: var Controller; screen: Screen;
              command: Command): seq[PlayerEvent] =
  ## What a command does when it ends.
  case command
  of leftCommand, rightCommand, upCommand, downCommand:
    if controller.held == command.toDirection: controller.held = none(Direction)
    @[]
  of actionCommand: screen.comeUp(leftButton)
  of alternateCommand: screen.comeUp(rightButton)
  else: @[]

func push(stick: StickPosition): float = min(1.0, hypot(stick.x, stick.y))
  ## How far a stick is from its middle.

func isPlayedWith*(before: bool; events: seq[PlayerEvent]): bool =
  ## Does the player use the controller, or the keys that stand for it, after this? It begins with
  ## a button or the stick, unless that only trembles, and ends when the mouse is used.
  result = before
  for event in events:
    case event.kind
    of commandBegun: result = result or event.command notin windowCommands
    of stickMoved:
      if event.stick.push > deadZone: result = true
    of mouseEvent, gamepadRemoved: result = false
    of keyEvent, commandEnded, folderEvent, steeringPressed, steeringReleased: discard

func moveStick*(controller: var Controller; position: StickPosition) =
  controller.stick = position
  if position.push > deadZone: controller.movesFreely = true

func letGo*(controller: var Controller; screen: Screen): seq[PlayerEvent] =
  ## The controller is gone: nothing is held any more.
  controller = Controller()
  @[toMouse(MouseState(x: screen.mouse.x, y: screen.mouse.y))]

func followStick(controller: var Controller; screen: Screen; seconds: float): seq[PlayerEvent] =
  ## Move the pointer the way the stick points, faster the further it is pushed.
  let push = controller.stick.push
  if push <= deadZone: return
  let distance = stickSpeed * push * seconds
  let x = controller.unmoved.x + controller.stick.x * distance
  let y = controller.unmoved.y + controller.stick.y * distance
  controller.unmoved = (x - trunc(x), y - trunc(y))
  var mouse = screen.mouse
  mouse.x = clamp(mouse.x + int(x), 0, pictureWidth - 1)
  mouse.y = clamp(mouse.y + int(y), 0, pictureHeight - 1)
  if mouse == screen.mouse: @[] else: @[toMouse(mouse)]

func update*(controller: var Controller; screen: Screen; seconds: float): seq[PlayerEvent] =
  ## What happens by itself when `seconds` have gone by.
  result = controller.followStick(screen, seconds)
  if controller.held.isNone: return
  controller.repeatIn -= seconds
  if controller.repeatIn <= 0:
    controller.repeatIn = nextRepeat
    result.add controller.go(screen, controller.held.get)

func findOnTurned(controller: var Controller; screen: Screen): Option[Place] =
  ## Where the pointer has to go on a page that L1 or R1 has led to, to stay on the same thing.
  controller.turned.isLeft = false
  if controller.turned.selected.isNone: return none(Place)
  let control = screen.controls.findAgain(controller.turned.selected.get)
  if control.isNone: return none(Place)
  controller.turned.pointer = control.get.middle
  some(controller.turned.pointer)

func rest*(controller: var Controller; screen: Screen; isUsed = true): seq[PlayerEvent] =
  ## Select something on a page that waits for the player, unless they are dragging something. On a
  ## new page a button that is down does not matter, as it was pressed on the one before. Where they
  ## are is remembered also when it is the mouse that is used, and not the controller.
  let isNew = controller.visits.isNew(screen.page)
  if screen.mouse.buttons != {} and not isNew: return @[]
  var place = controller.visits.lookAt(screen.page, (screen.mouse.x, screen.mouse.y))
  if isNew and controller.turned.isLeft: place = controller.findOnTurned(screen)
  if not isUsed or screen.typing.isTyping: @[]
  elif place.isNone or controller.movesFreely: controller.settle(screen)
  else: @[toMouse(MouseState(x: place.get.x, y: place.get.y, buttons: screen.mouse.buttons))]
