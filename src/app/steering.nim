## Playing with the keyboard alone, and which device the player uses now.

import std/options
import ../ui/controls
import controller, player_input

# --- Device use ---
# Whether the player uses the mouse now, or the controller or the keys that stand for it.
#
# Something is only selected, and glows, for who uses the controller. When they only move the mouse
# to go to another window, that must not be lost.

type DeviceUse* = object
  isController*: bool
  left: Option[MouseState]
    ## where the controller had the pointer, if the mouse was moved since, but has clicked nothing

func beginController(use: var DeviceUse) = use = DeviceUse(isController: true)

func noteMouse(use: var DeviceUse; mouse, pointer: MouseState) =
  if mouse.buttons != {}: use.left = none(MouseState)
  elif use.isController: use.left = some(MouseState(x: pointer.x, y: pointer.y))
  use.isController = false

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
