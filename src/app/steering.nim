## Playing with the keyboard alone, with a finger or with the wheel of the mouse, and which device
## the player uses now.

import std/[math, options, sequtils]
import ../ui/controls
import controller, navigation, player_input

# --- Device use ---
# Whether the player uses the mouse now, or the controller or the keys that stand for it.
#
# Something is only selected, and glows, for who uses the controller. When they only move the mouse
# to go to another window, that must not be lost.

type DeviceUse* = object
  isController*: bool
  isFinger*: bool ## on a touch screen
  left: Option[MouseState]
    ## where the controller had the pointer, if the mouse was moved since, but has clicked nothing

func beginController(use: var DeviceUse) = use = DeviceUse(isController: true)

func noteMouse(use: var DeviceUse; mouse, pointer: MouseState) =
  if mouse.buttons != {}: use.left = none(MouseState)
  elif use.isController: use.left = some(MouseState(x: pointer.x, y: pointer.y))
  (use.isController, use.isFinger) = (false, false)

func follow*(use: var DeviceUse; events: seq[PlayerEvent]; pointer: MouseState): seq[PlayerEvent] =
  ## Learn from the events what is used after them. The `pointer` is where it was before them. What
  ## has to be done are the events, and when the player goes to another window it can be more. A
  ## stick that only trembles is not used.
  result = @[]
  for event in events:
    result.add event
    case event.kind
    of commandBegun:
      if event.command notin windowCommands: use.beginController
    of stickMoved:
      if event.stick.isPushed: use.beginController
    of mouseEvent: use.noteMouse(event.mouse, pointer)
    of wheelEvent: use.noteMouse(pointer, pointer)
    of touchEvent: use = DeviceUse(isFinger: true)
    of gamepadRemoved: use = DeviceUse()
    of windowLeft:
      if use.left.isSome:
        result.add toMouse(use.left.get)
        use.beginController
    of keyEvent, commandEnded, steeringPressed, steeringReleased, windowClosed: discard

# --- Steering ---
# Which commands the keys stand for.
#
# A tap on Ctrl is the action command, and one on Alt the alternate one. They only count when they
# come up without another key in between, as the system has uses for both, such as Alt+Tab. On a
# button that counts again and again, Ctrl begins earlier and can be held. With Ctrl or Shift held,
# the arrow keys drag what is selected: a Mac keeps Ctrl and the arrows for itself, so that Shift
# is needed there.
#
# While a text is typed, Backspace belongs to it, and the others do nothing. For a player who uses
# the mouse, Ctrl and Alt do nothing. Enter presses the page's Done, as in the original. For a
# player who has selected something it is the done command, which also means something on the front
# menus.

type Steering* = object
  held: set[SteeringKey] ## whose commands have begun
  tapped: Option[SteeringKey] ## one of the `modifiers`, if no other key was pressed since
  down: set[SteeringKey] ## the `modifiers` that are held
  acting: Option[SteeringKey] ## the one whose action command has begun and lasts
  tappedFor: float ## seconds that the tapped one has been held

const
  modifiers = {ctrlSteers, altSteers, shiftSteers}
  draggers = {ctrlSteers, shiftSteers}
  holdTime = 0.2 ## seconds until Ctrl counts as held
  arrows = {leftSteers, rightSteers, upSteers, downSteers}

func toCommand(key: SteeringKey): Command =
  case key
  of leftSteers: leftCommand
  of rightSteers: rightCommand
  of upSteers: upCommand
  of downSteers: downCommand
  of ctrlSteers, shiftSteers: actionCommand
  of backspaceSteers, altSteers: alternateCommand
  of pageUpSteers: previousPageCommand
  of pageDownSteers: nextPageCommand
  of homeSteers: topCommand
  of endSteers: bottomCommand
  of deleteSteers: backCommand

func press(steering: var Steering; event: PlayerEvent; isTyping: bool): seq[PlayerEvent] =
  let key = event.key
  if key in modifiers:
    if not event.isRepeated:
      steering.tapped = if steering.down == {}: some(key) else: none(SteeringKey)
      steering.tappedFor = 0
      steering.down.incl key
    return @[]
  steering.tapped = none(SteeringKey)
  if isTyping: return if key == backspaceSteers: @[toKey(backspaceKey)] else: @[]
  if event.isRepeated or key in steering.held: return @[] # commands repeat in their own way
  result = @[]
  let draggersDown = steering.down * draggers
  if key in arrows and draggersDown != {} and steering.acting.isNone:
    for dragger in draggersDown: steering.acting = some(dragger)
    result.add steering.acting.get.toCommand.begin
  steering.held.incl key
  result.add key.toCommand.begin

func release(steering: var Steering; event: PlayerEvent;
             isTyping, hasSelected: bool): seq[PlayerEvent] =
  let key = event.key
  if key notin modifiers:
    if key notin steering.held: return @[]
    steering.held.excl key
    return @[key.toCommand.finish]
  let isTap = steering.tapped == some(key) and key != shiftSteers and not event.isLost
  steering.down.excl key
  steering.tapped = none(SteeringKey)
  if steering.acting == some(key):
    steering.acting = none(SteeringKey)
    @[key.toCommand.finish]
  elif isTap and hasSelected and not isTyping: @[key.toCommand.begin, key.toCommand.finish]
  else: @[]

func steer*(steering: var Steering; event: PlayerEvent;
            isTyping, hasSelected: bool): seq[PlayerEvent] =
  ## What an event stands for, if it comes from one of these keys. The others stay what they are.
  ## `hasSelected` tells whether the player has selected something without the mouse.
  case event.kind
  of steeringPressed: steering.press(event, isTyping)
  of steeringReleased: steering.release(event, isTyping, hasSelected)
  else:
    if event.kind != stickMoved: steering.tapped = none(SteeringKey) # a stick often trembles
    let isEnter = event.kind == keyEvent and event.code == enterKey.code
    if isEnter and hasSelected and not isTyping: @[doneCommand.begin, doneCommand.finish]
    else: @[event]

func isWaiting*(steering: Steering): bool = steering.tapped.isSome
  ## Does time decide what a key means?

func update*(steering: var Steering; seconds: float; canRepeat: bool): seq[PlayerEvent] =
  ## What happens by itself when `seconds` have gone by. `canRepeat` tells whether a button is
  ## selected that counts again and again.
  steering.tappedFor += seconds
  if steering.tapped != some(ctrlSteers) or steering.tappedFor < holdTime or not canRepeat:
    return @[]
  steering.tapped = none(SteeringKey)
  steering.acting = some(ctrlSteers)
  @[actionCommand.begin]

# --- Finger ---
# What a finger on a touch screen does. For the game it is a mouse, but it has no second button and
# can do some things that a mouse cannot.
#
# So when a finger comes down, that is no click yet. It is one with the left button when the finger
# is lifted, and with the right one when it rests for a moment. When it moves to a side, it turns
# the pages like those of a book, or changes the speed of a match. What can be dragged follows it,
# and a button that counts again and again begins to count at once. A swipe from the edge of the
# screen is for the system: with it Android shows its bars, or goes back.

type
  FingerState = enum
    isUp
    isUndecided ## It can still become any of these.
    isMouse ## It holds a button of a mouse down.
    isDone ## It means nothing more until it is lifted.
  Fingertip* = object
    state: FingerState
    button: MouseButton ## that it holds down as a mouse
    start: Touch ## where it came down
    page: int ## the number of the page there
    drags: bool ## Can be dragged what is there?
    hasMoved: bool ## further than a finger that only rests
    restedFor: float ## seconds

const
  swipeLength = 60 ## of the picture's pixels
  swipeSlope = 2 ## A swipe goes more than so many times as far aside as up or down.
  restReach = 15 ## A finger is never quite still.
  restTime = 0.5 ## seconds

func toMouse(finger: Fingertip; touch: Touch): PlayerEvent =
  ## A mouse in the place of the finger.
  toMouse(MouseState(x: touch.x, y: touch.y, buttons: if touch.isDown: {finger.button} else: {}))

func hold(finger: var Fingertip; button: MouseButton): PlayerEvent =
  ## From now on it is a mouse, whose button went down where the finger did.
  (finger.state, finger.button) = (isMouse, button)
  finger.toMouse(finger.start)

func meaningOfSwipe(page: ShownPage; isToRight: bool): Command =
  ## Only during a match there are no pages to turn.
  if page.controls.anyIt(some(it.number) in page.opening.turns):
    if isToRight: previousPageCommand else: nextPageCommand
  elif isToRight: fasterCommand
  else: slowerCommand

func decide(finger: var Fingertip; touch: Touch; page: ShownPage): seq[PlayerEvent] =
  ## What it means that a finger is there now, after it came down somewhere.
  let (aside, along) = (touch.x - finger.start.x, touch.y - finger.start.y)
  if max(abs(aside), abs(along)) > restReach: finger.hasMoved = true
  if not finger.hasMoved:
    let place = MouseState(x: finger.start.x, y: finger.start.y)
    return if touch.isDown or touch.isTaken: @[] else: place.click(leftButton)
  if finger.drags: return @[finger.hold(leftButton), finger.toMouse(touch)]
  if touch.isAtEdge or abs(aside) < swipeLength or abs(aside) <= swipeSlope * abs(along): return @[]
  finger.state = isDone
  @[page.meaningOfSwipe(isToRight = aside > 0).begin]

func move*(finger: var Fingertip; touch: Touch; page: ShownPage): seq[PlayerEvent] =
  ## What it means that a finger comes down on a page, moves there, or is lifted.
  if finger.state == isUp and touch.isDown:
    let touched = page.controls.findAt(touch.x, touch.y).get(Control())
    finger = Fingertip(state: if touched.repeats: isMouse else: isUndecided, start: touch,
                       page: page.number, drags: touched.isDraggable)
  if finger.state == isUndecided and page.number != finger.page: finger.state = isDone
  result = case finger.state
    of isMouse: @[finger.toMouse(touch)]
    of isUndecided: finger.decide(touch, page)
    of isUp, isDone: @[]
  if not touch.isDown: finger.state = isUp

func isWaiting*(finger: Fingertip): bool = finger.state == isUndecided and not finger.hasMoved
  ## Does time decide what it means?

func update*(finger: var Fingertip; seconds: float; page: ShownPage): seq[PlayerEvent] =
  ## What happens by itself when `seconds` have gone by.
  finger.restedFor += seconds
  if not finger.isWaiting or finger.restedFor < restTime or page.number != finger.page: @[]
  else: @[finger.hold(rightButton)]

# --- Wheel ---
# Each notch of a wheel turns a page. Two fingers on a trackpad send very many small steps instead,
# and the system goes on with them for a while after the fingers are lifted. So all that comes
# without a pause turns one page, unless it changes its direction or gets much faster again, as it
# does when the player moves their fingers once more. An amount changes with all of it.

type Wheel* = object
  isSmooth: bool ## Does it have steps smaller than a notch?
  rolled: float ## notches since it began to move
  uncounted: float ## those of them that have not changed an amount yet
  last: float ## when it moved last, in seconds
  turned: Option[float] ## when it has turned a page since it began to move
  slowest: Option[float] ## step since it could be the system that goes on

const
  rollPause = 0.15 ## seconds after which it begins to move anew
  ownTime = 0.3 ## seconds after a page is turned in which the fingers may still get faster
  muchFaster = 3.0 ## times as fast as before
  almostNotch = 0.95 ## as parts of a notch may not make a whole one exactly
  smoothStep = 4.0 ## notches of a trackpad that change an amount by one

func isNewMove(wheel: Wheel; roll: Roll): bool =
  ## Does the player move it anew?
  roll.at - wheel.last > rollPause or roll.notches * wheel.rolled < 0 or
    wheel.slowest.isSome and abs(roll.notches) > muchFaster * wheel.slowest.get

func countSteps(wheel: var Wheel): int =
  ## By how much an amount changes now.
  let size = if wheel.isSmooth: smoothStep else: 1.0
  result = int(wheel.uncounted / size + (1 - almostNotch) * sgn(wheel.uncounted).float)
  wheel.uncounted -= result.float * size

func turnPage(wheel: var Wheel; roll: Roll): Option[Way] =
  ## Where to turn the page, if it is to be turned.
  let step = abs(roll.notches)
  if wheel.isSmooth and wheel.turned.isSome:
    if roll.at - wheel.turned.get > ownTime:
      wheel.slowest = some(min(step, wheel.slowest.get(step)))
    return none(Way)
  if abs(wheel.rolled) < almostNotch: return none(Way)
  wheel.turned = some(roll.at)
  some(if roll.notches < 0: goesBack else: goesOn)

func turn*(wheel: var Wheel; roll: Roll): WheelTurn =
  ## What it means that the wheel has turned.
  if roll.notches == 0: return WheelTurn() # as it only moves aside
  if wheel.isNewMove(roll): wheel = Wheel()
  wheel.last = roll.at
  wheel.rolled += roll.notches
  wheel.uncounted += roll.notches
  if roll.notches != round(roll.notches): wheel.isSmooth = true
  WheelTurn(page: wheel.turnPage(roll), steps: wheel.countSteps)
