## Playing with the keyboard alone: which commands the keys stand for.
##
## A tap on Ctrl is the action command, and one on Alt the alternate one. They only count when they
## come up without another key in between, as the system has uses for both, such as Alt+Tab. On a
## button that counts again and again, Ctrl begins earlier and can be held. With Ctrl or Shift held,
## the arrow keys drag what is selected: a Mac keeps Ctrl and the arrows for itself, so that Shift
## is needed there.
##
## While a text is typed, Backspace belongs to it, and the others do nothing. For a player who uses
## the mouse, Ctrl and Alt do nothing. Enter is none of these keys: it always presses the page's
## Done, as in the original.

import std/options
import keyboard, player_event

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
    @[event]

func update*(steering: var Steering; seconds: float; canRepeat: bool): seq[PlayerEvent] =
  ## What happens by itself when `seconds` have gone by. `canRepeat` tells whether a button is
  ## selected that counts again and again.
  steering.tappedFor += seconds
  if steering.tapped != some(ctrlSteers) or steering.tappedFor < holdTime or not canRepeat:
    return @[]
  steering.tapped = none(SteeringKey)
  steering.acting = some(ctrlSteers)
  @[actionCommand.begin]
