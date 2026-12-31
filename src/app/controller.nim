## Playing without a mouse: what the commands of the player do to the pointer, page after page.

import std/[math, options, sequtils, strutils]
import ../ui/[controls, page_parts, pictures, typing]
import navigation, player_input
from ../ui/areas import area

# --- Letters ---
# They are chosen one after another, for typing without a keyboard.

type Alphabet = object
  letters: string ## in their order
  hasBothCases: bool ## Do they have capitals too, or does each stand for both?

const
  names = Alphabet(letters: "abcdefghijklmnopqrstuvwxyz '-.0123456789")
  paths = Alphabet(letters: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ '-.0123456789" &
                            "_~:\\/", hasBothCases: true)
    ## for a folder, where a capital can be another letter, and the last one is needed most

func nextLetter(alphabet: Alphabet; letter: char; step: int; capital: bool): char =
  ## The letter `step` places after this one, and around at the end.
  let place = alphabet.letters.find(if alphabet.hasBothCases: letter else: letter.toLowerAscii)
  let next = alphabet.letters[euclMod(place + step, alphabet.letters.len)]
  if capital and not alphabet.hasBothCases: next.toUpperAscii else: next

func firstLetter(alphabet: Alphabet; step: int; capital: bool): char =
  ## The letter to begin with when going forwards, or backwards with a negative `step`.
  let letter = if step > 0: alphabet.letters[0] else: alphabet.letters[^1]
  if capital and not alphabet.hasBothCases: letter.toUpperAscii else: letter

# --- Visits ---
# The screens that the player has been on since the main menu, for who goes from button to button.
#
# A new screen has a place to begin at. When the player comes back to a screen, such as the squad
# after the page of a player, they are where they left it. That is also so for the main menu, but it
# is a new screen on each day, and the others are forgotten there.

type
  Place* = tuple[x, y: int] ## of the pointer
  Visit = object
    screen: string
    place: Place ## where the pointer was last
  Visits = object
    page: int ## the number of the last one that was looked at
    screen: string ## of that page
    visits: seq[Visit] ## each screen once, and those that led to it before it

func findStart(page: ShownPage): Option[Place] =
  ## What the page says, or else its `Done`.
  var start = none(Control)
  if page.opening.start.isSome: start = page.controls.find(page.opening.start.get)
  if start.isNone: start = page.controls.find(doneTarget)
  if start.isSome: some(start.get.middle) else: none(Place)

func goBack(visits: var Visits; screen: string): Option[Place] =
  ## Where the player was on a screen, if they have been there. What came after it is over.
  for i, visit in visits.visits:
    if visit.screen == screen:
      result = some(visit.place)
      visits.visits.setLen(i + 1)
      return
  none(Place)

func note(visits: var Visits; place: Place) =
  ## Remember where the pointer is.
  if visits.screen == "": return
  if visits.visits.len == 0 or visits.visits[^1].screen != visits.screen:
    visits.visits.add Visit(screen: visits.screen)
  visits.visits[^1].place = place

func isNew*(visits: Visits; page: ShownPage): bool = page.number != visits.page
  ## Has nobody looked at this page yet?

func lookAt*(visits: var Visits; page: ShownPage; pointer: Place): Option[Place] =
  ## Where the pointer has to go on this page, if it is a new one.
  result = none(Place)
  if visits.isNew(page):
    let screen = page.opening.screen
    let isSame = screen != "" and screen == visits.screen
    (visits.page, visits.screen) = (page.number, screen)
    if page.opening.isHome: visits.visits.keepItIf(it.screen == screen)
    if not isSame or page.opening.isHome:
      result = visits.goBack(screen)
      if result.isNone: result = page.findStart
  visits.note(result.get(pointer))

# --- Controller ---
# A controller has a button for each command, and `steering.nim` tells which keys stand for them.
# The left stick moves the pointer freely, and the directions jump from control to control. The
# action command is the left mouse button and the alternate command the right one. So something is
# dragged when the pointer moves before the action command ends. When the page is turned, the same
# row stays selected. At the end of a row of a list with nothing beside it, the directions go to its
# other end, and from the last row of the screen to the first, also up and down in a list. On a
# button that goes forward or back, the action command goes forward and the alternate command back.
# In a row with two amounts, the commands of L1 and R1 hold the buttons for less and for more of the
# first one, and those of L2 and R2 the buttons of the second one, whichever of them is selected.
# All that goes step by step has its `Steps`: what the directions, the wheel or these commands do
# there is to click the button for one of the two ways.
#
# With the directions something is always selected: what the pointer is on, or else what is nearest
# to it. On a new screen the pointer goes to the place to begin at, which `Visits` finds. It
# never jumps for a player who has moved it with the stick last.
#
# While a text is typed, up and down change its last letter, right adds one, left takes one away,
# the action command and Done accept the text and to go back gives up. Only who points with the
# stick can press the buttons of that page.
#
# Done is the Enter key, which presses the button with that name. The front menus have none, and
# there it presses what is selected, if that is not guarded.

type
  Screen* = object
    ## What the controller works with.
    page*: ShownPage
    mouse*: MouseState
    typing*: Typing
  Controller* = object
    held: Option[Direction]
    repeatIn: float ## seconds until a held direction repeats
    wentAside, wentAlong: Option[Direction] ## to which side last, and whether up or down
    column: tuple[control: Control; pointer: Place]
      ## what the player goes up or down from, also past wide buttons, as long as the pointer is
      ## where that has led to
    stick: StickPosition
    movesFreely: bool ## the stick was used last, and not a direction
    unmoved: tuple[x, y: float] ## parts of a pixel that the stick has still to move the pointer
    hurriedFor: float ## seconds that the stick has been all the way
    typesCapitals: bool
    visits: Visits
    turned: TurnedPage
    counting: Option[Counting]
  Counting = object
    ## A button for less or for more of an amount that a command holds down.
    command: Command
    button: Place
    page: int ## the number of the page
    pointer: Place ## where it goes back to
  TurnedPage = object
    ## The page from which the player has gone to the one before or after it.
    isLeft: bool ## The next new page is the one that it was turned to.
    selected: Option[Control]
    pointer: Place ## Where that is on the page now. It is still selected if the pointer is there.
    sideways: Option[Direction] ## if it was a direction that has turned the page

const
  firstRepeat = 0.35 ## seconds that a direction is held before it repeats
  nextRepeat = 0.09
  deadZone = 0.2 ## a stick that far from its middle still rests
  allTheWay = 0.9 ## Some sticks come no further.
  # Pixels of the picture a second:
  slowest = 30.0 ## with the stick hardly pushed
  quick = 700.0 ## at first, with the stick all the way
  quickest = 1600.0 ## when it has been so for `hurryTime`
  hurryTime = 0.6
  slowness = 1.5 ## The higher it is, the slower the pointer is while the stick is not all the way.
  turnButtons: array[Way, MouseButton] = [previousPageButton, nextPageButton]

func controls(screen: Screen): seq[Control] = screen.page.controls

func alphabet(screen: Screen): Alphabet = (if screen.page.opening.takesPath: paths else: names)

func pointAt(screen: Screen; control: Control): MouseState =
  let (x, y) = control.middle
  MouseState(x: x, y: y, buttons: screen.mouse.buttons)

func click*(mouse: MouseState; button: MouseButton): seq[PlayerEvent] =
  ## Press and release a button there.
  @[toMouse(MouseState(x: mouse.x, y: mouse.y, buttons: mouse.buttons + {button})),
    toMouse(MouseState(x: mouse.x, y: mouse.y, buttons: mouse.buttons - {button}))]

func findSelected*(controller: Controller; screen: Screen): Option[Control] =
  ## What the action command counts for. While a text is typed, that is only what the stick points
  ## at.
  let (x, y) = (screen.mouse.x, screen.mouse.y)
  if controller.movesFreely: screen.controls.findAt(x, y)
  elif screen.typing.isTyping: none(Control)
  else: screen.controls.findNearest(x, y)

func settle(controller: Controller; screen: Screen): seq[PlayerEvent] =
  ## Move the pointer to what is selected, if it is not there.
  let selected = controller.findSelected(screen)
  if selected.isNone or screen.controls.findAt(screen.mouse.x, screen.mouse.y).isSome: @[]
  else: @[toMouse(screen.pointAt(selected.get))]

func pressDown(controller: Controller; screen: Screen; button: MouseButton): seq[PlayerEvent] =
  ## Press a mouse button on what is selected. For who goes from one control to the next, that is in
  ## its middle: what is dragged from there also lands in the middle of its goal.
  let selected = controller.findSelected(screen)
  let isBeside = selected.isSome and selected.get.middle != (screen.mouse.x, screen.mouse.y)
  result = if isBeside and not controller.movesFreely: @[toMouse(screen.pointAt(selected.get))]
           else: @[]
  var mouse = if result.len > 0: result[^1].mouse else: screen.mouse
  mouse.buttons.incl button
  result.add toMouse(mouse)

func comeUp(screen: Screen; button: MouseButton): seq[PlayerEvent] =
  var mouse = screen.mouse
  mouse.buttons.excl button
  @[toMouse(mouse)]

func clickBeside(mouse, rest: MouseState; button = leftButton; times = 1): seq[PlayerEvent] =
  ## Click somewhere, and let the pointer be where it rests.
  if times == 0: @[]
  else: @[toMouse(mouse)] & click(mouse, button).cycle(times) & toMouse(rest)

func findStep(screen: Screen; steps: Steps; way: Way): Option[MouseState] =
  ## Where a click leads one step that way, if there is a button for it. On one with arrows that is
  ## the middle of a half.
  let button = if steps[way].isSome: screen.controls.find(steps[way].get) else: none(Control)
  if button.isNone: return none(MouseState)
  var place = screen.pointAt(button.get)
  if button.get.hasArrows: place.x += way.step * (button.get.width div 4)
  some(place)

func choose(controller: Controller; screen: Screen; button: MouseButton): seq[PlayerEvent] =
  ## Click what is selected, or begin to drag it.
  let selected = controller.findSelected(screen)
  if selected.isNone or not selected.get.hasArrows or screen.mouse.buttons != {}:
    return controller.pressDown(screen, button)
  result = controller.settle(screen)
  let rest = if result.len > 0: result[^1].mouse else: screen.mouse
  let way = if button == leftButton: goesOn else: goesBack
  result.add clickBeside(screen.findStep(selected.get.steps, way).get, rest)

func replaceLetter(controller: var Controller; screen: Screen; step: int): seq[PlayerEvent] =
  ## Put another letter in the place of the last one, with the same case.
  let last = screen.typing.lastLetter
  if last.isNone:
    controller.typesCapitals = true
    return @[toKey(screen.alphabet.firstLetter(step, capital = true))]
  if last.get.isAlphaAscii: controller.typesCapitals = last.get.isUpperAscii
  let next = screen.alphabet.nextLetter(last.get, step, controller.typesCapitals)
  @[toKey(backspaceKey), toKey(next)]

func addLetter(controller: var Controller; screen: Screen): seq[PlayerEvent] =
  ## Add a letter, a capital at the start of a word.
  let last = screen.typing.lastLetter
  controller.typesCapitals = last.isNone or last.get == ' '
  @[toKey(screen.alphabet.firstLetter(1, controller.typesCapitals))]

func findNext(screen: Screen; direction: Direction; lean: Lean; column: Control;
              isHeld: bool): Option[Control] =
  ## What a direction leads to. If it is held, that ends with the last row of the screen, and if
  ## something is dragged, at every end. Who goes up or down stays in their column, also from a wide
  ## button below or above several.
  let here = screen.controls.findAt(screen.mouse.x, screen.mouse.y)
  var start = here.get(Control(area: area(screen.mouse.x, screen.mouse.y, 0, 0)))
  if here.isSome and screen.controls.isInList(start):
    result = screen.controls.findNextInList(start, direction, lean)
  else:
    if here.isSome and direction in {up, down}: start = start.narrowed(column)
    result = screen.controls.findNext(start, direction, lean)
  if screen.mouse.buttons != {}:
    return if result.isSome and result.get.isBeyond(start, direction): result else: none(Control)
  if result.isNone and not isHeld: result = screen.controls.findAcross(start, direction, lean)

func turnSideways(controller: var Controller; screen: Screen; direction: Direction;
                  next: Option[Control]; isHeld: bool): Option[seq[PlayerEvent]] =
  ## Go left or right from the end of a row to the page beside this one, if the list has any. If the
  ## direction is held, it stops there.
  result = none(seq[PlayerEvent])
  if direction in {up, down} or screen.mouse.buttons != {}: return
  let here = screen.controls.findAt(screen.mouse.x, screen.mouse.y)
  if here.isNone or not screen.controls.isInList(here.get): return
  if next.isSome and next.get.isBeyond(here.get, direction): return
  let way = if direction == toLeft: goesBack else: goesOn
  let step = screen.findStep(screen.page.opening.columns, way)
  if step.isNone: return
  if isHeld: return some(newSeq[PlayerEvent]())
  controller.turned = TurnedPage(isLeft: true, selected: here, sideways: some(direction))
  result = some(clickBeside(step.get, screen.mouse, turnButtons[way]))

func go(controller: var Controller; screen: Screen; direction: Direction;
        isHeld = false): seq[PlayerEvent] =
  ## Do what a direction means now.
  if screen.typing.isTyping:
    return case direction
      of up: controller.replaceLetter(screen, 1)
      of down: controller.replaceLetter(screen, -1)
      of toLeft: @[toKey(backspaceKey)]
      of toRight: controller.addLetter(screen)
  let isAside = direction in {toLeft, toRight}
  let lean = if isAside: controller.wentAlong else: controller.wentAside
  if isAside: controller.wentAside = some(direction) else: controller.wentAlong = some(direction)
  let pointer: Place = (screen.mouse.x, screen.mouse.y)
  let here = screen.controls.findAt(pointer.x, pointer.y)
  if here.isSome and (controller.column.pointer != pointer or
                      not here.get.isAcross(controller.column.control)):
    controller.column.control = here.get
  let next = screen.findNext(direction, lean, controller.column.control, isHeld)
  if next.isSome and not isAside: controller.column.pointer = next.get.middle
  let events = controller.turnSideways(screen, direction, next, isHeld)
  if events.isSome: events.get
  elif next.isSome: @[toMouse(screen.pointAt(next.get))] else: @[]

func findCounter(controller: Controller; screen: Screen; command: Command): Option[Place] =
  ## The button for less or for more that a command holds down, if one in a row with two amounts is
  ## selected.
  result = none(Place)
  let selected = controller.findSelected(screen)
  if selected.isNone: return
  let amounts = screen.controls.amountsBeside(selected.get)
  if amounts.len != 2: return
  let (amount, way) = case command
    of previousPageCommand: (0, goesBack)
    of nextPageCommand: (0, goesOn)
    of topCommand: (1, goesBack)
    of bottomCommand: (1, goesOn)
    else: return
  let place = screen.findStep(amounts[amount], way)
  if place.isSome: result = some((place.get.x, place.get.y))

func count(controller: var Controller; screen: Screen; command: Command;
           button: Place): seq[PlayerEvent] =
  ## Hold a button for less or for more down, unless another one is.
  if screen.mouse.buttons != {}: return @[]
  controller.counting = some(Counting(command: command, button: button, page: screen.page.number,
                                      pointer: (screen.mouse.x, screen.mouse.y)))
  @[toMouse(MouseState(x: button.x, y: button.y)),
    toMouse(MouseState(x: button.x, y: button.y, buttons: {leftButton}))]

func stopCounting(controller: var Controller; screen: Screen; command: Command): seq[PlayerEvent] =
  ## Let that button go. The pointer goes back to what was selected, if the player is still there.
  if controller.counting.isNone or controller.counting.get.command != command: return @[]
  let counting = controller.counting.get
  controller.counting = none(Counting)
  result = screen.comeUp(leftButton)
  if screen.page.number == counting.page and (screen.mouse.x, screen.mouse.y) == counting.button:
    result.add toMouse(MouseState(x: counting.pointer.x, y: counting.pointer.y))

func turnPage*(controller: var Controller; screen: Screen; way: Way): seq[PlayerEvent] =
  ## Click the button that turns the pages, if there is one, and let the pointer be where it was.
  let step = screen.findStep(screen.page.opening.turns, way)
  if screen.typing.isTyping or screen.mouse.buttons != {} or step.isNone: return @[]
  let pointer = (screen.mouse.x, screen.mouse.y)
  if controller.turned.selected.isNone or controller.turned.pointer != pointer:
    controller.turned.selected = controller.findSelected(screen)
    controller.turned.pointer = pointer
  controller.turned.isLeft = true
  clickBeside(step.get, screen.mouse, turnButtons[way])

func changeHere*(screen: Screen; turn: WheelTurn): Option[seq[PlayerEvent]] =
  ## What the wheel changes where the pointer is, or none if nothing there can be changed. An amount
  ## becomes more when the wheel turns up, but choices are in a list, where up leads back.
  let mouse = screen.mouse
  if mouse.buttons != {}: return some(newSeq[PlayerEvent]())
  let steps = screen.controls.findSteps(mouse.x, mouse.y)
  if steps == default(Steps): return none(seq[PlayerEvent])
  let isAmount = steps[goesBack] != steps[goesOn]
  let way = if not isAmount: turn.page.get(goesOn)
            elif turn.steps < 0: goesOn
            else: goesBack
  let count = if isAmount: abs(turn.steps) else: ord(turn.page.isSome)
  some(clickBeside(screen.findStep(steps, way).get, mouse, times = count))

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

func finish(controller: Controller; screen: Screen): seq[PlayerEvent] =
  ## Press `Done`, or on a front menu what the directions have selected.
  if not screen.page.opening.isHome or controller.movesFreely: return @[toKey(enterKey)]
  let selected = controller.findSelected(screen)
  let isGuarded = selected.isSome and some(selected.get.number) == screen.page.opening.guarded
  if selected.isNone or isGuarded or screen.mouse.buttons != {}: return @[]
  let place = screen.pointAt(selected.get)
  @[toMouse(place)] & place.click(leftButton)

func press*(controller: var Controller; screen: Screen; command: Command): seq[PlayerEvent] =
  ## What a command does when it begins.
  let isTyping = screen.typing.isTyping
  let onlyTypes = isTyping and controller.findSelected(screen).isNone
  controller.turned.isLeft = false
  let counter = controller.findCounter(screen, command)
  if counter.isSome: return controller.count(screen, command, counter.get)
  case command
  of leftCommand, rightCommand, upCommand, downCommand:
    controller.held = command.toDirection
    controller.movesFreely = false
    controller.repeatIn = firstRepeat
    controller.go(screen, controller.held.get)
  of actionCommand: (if onlyTypes: @[toKey(enterKey)] else: controller.choose(screen, leftButton))
  of alternateCommand: (if onlyTypes: @[] else: controller.choose(screen, rightButton))
  of doneCommand: controller.finish(screen)
  of speedCommand: @[toKey(' ')]
  of fasterCommand, slowerCommand:
    if isTyping: @[] else: @[toKey(if command == fasterCommand: '+' else: '-')]
  of previousPageCommand: controller.turnPage(screen, goesBack)
  of nextPageCommand: controller.turnPage(screen, goesOn)
  of topCommand: controller.goToEnd(screen, up)
  of bottomCommand: controller.goToEnd(screen, down)
  of backCommand: @[toKey(backKey)]
  of mainMenuCommand: @[toKey(if isTyping: enterKey else: escapeKey)]
  of quitCommand, fullScreenCommand, screenshotCommand: @[] # for the window

func release*(controller: var Controller; screen: Screen;
              command: Command): seq[PlayerEvent] =
  ## What a command does when it ends.
  case command
  of leftCommand, rightCommand, upCommand, downCommand:
    if controller.held == command.toDirection: controller.held = none(Direction)
    @[]
  of actionCommand: screen.comeUp(leftButton)
  of alternateCommand: screen.comeUp(rightButton)
  of previousPageCommand, nextPageCommand, topCommand, bottomCommand:
    controller.stopCounting(screen, command)
  else: @[]

func push(stick: StickPosition): float = min(1.0, hypot(stick.x, stick.y))
  ## How far a stick is from its middle.

func isPushed*(stick: StickPosition): bool = stick.push > deadZone
  ## Is it not only trembling?

func moveStick*(controller: var Controller; position: StickPosition) =
  controller.stick = position
  if position.isPushed: controller.movesFreely = true

func needsPointer*(controller: Controller): bool = controller.movesFreely
  ## Does the player have to see the pointer? With the directions the glow says where they are.

func isMoving*(controller: Controller): bool = controller.held.isSome or controller.stick.isPushed
  ## Does something go on by itself?

func letGo*(controller: var Controller; screen: Screen): seq[PlayerEvent] =
  ## The controller is gone: nothing is held any more.
  controller = Controller()
  @[toMouse(MouseState(x: screen.mouse.x, y: screen.mouse.y))]

func speedUp(controller: var Controller; seconds: float): float =
  ## How fast the stick moves the pointer now. A small push is for small steps, and with the stick
  ## all the way it gets faster and faster for a while.
  let strength = min(1.0, (controller.stick.push - deadZone) / (allTheWay - deadZone))
  controller.hurriedFor = if strength < 1: 0.0 else: min(hurryTime, controller.hurriedFor + seconds)
  let top = quick + (quickest - quick) * controller.hurriedFor / hurryTime
  slowest + (top - slowest) * pow(strength, slowness)

func followStick(controller: var Controller; screen: Screen; seconds: float): seq[PlayerEvent] =
  ## Move the pointer the way the stick points.
  if not controller.stick.isPushed:
    controller.hurriedFor = 0
    return @[]
  let (stickX, stickY) = controller.stick
  let distance = controller.speedUp(seconds) * seconds / hypot(stickX, stickY)
  let x = controller.unmoved.x + stickX * distance
  let y = controller.unmoved.y + stickY * distance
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
    result.add controller.go(screen, controller.held.get, isHeld = true)

func findOnTurned(controller: var Controller; screen: Screen): Option[Place] =
  ## Where the pointer has to go when the page was turned, to stay on the same thing.
  controller.turned.isLeft = false
  if controller.turned.selected.isNone: return none(Place)
  let (before, sideways) = (controller.turned.selected.get, controller.turned.sideways)
  let control = if sideways.isNone: screen.controls.findAgain(before)
                else: screen.controls.findOnNextPage(before, sideways.get)
  if control.isNone: return none(Place)
  if sideways.isSome: controller.turned = TurnedPage(selected: control)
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
