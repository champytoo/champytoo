## Playing with the keyboard alone: some keys do what the buttons of a controller do.
##
## The arrow keys are the directions, Enter is A, Backspace is X, Page Up and Page Down are L1 and
## R1, Home and End are L2 and R2, and Delete is B. While a text is typed, Enter and Backspace
## belong to it, and the others do nothing. For a player who uses the mouse, Enter presses the
## page's Done, as in the original.

import keyboard, player_action

type Steering* = object
  held: set[GamepadButton] ## that keys stand for

func toCode(key: SteeringKey): seq[PlayerAction] =
  ## What a key is for a text, or for a page when nothing is selected.
  case key
  of enterSteers: @[toKey(enterKey)]
  of backspaceSteers: @[toKey(backspaceKey)]
  else: @[]

func toButton(key: SteeringKey): GamepadButton =
  case key
  of leftSteers: padLeft
  of rightSteers: padRight
  of upSteers: padUp
  of downSteers: padDown
  of enterSteers: padA
  of backspaceSteers: padX
  of pageUpSteers: padL1
  of pageDownSteers: padR1
  of homeSteers: padL2
  of endSteers: padR2
  of deleteSteers: padB

func steer*(steering: var Steering; action: PlayerAction;
            isTyping, hasSelected: bool): seq[PlayerAction] =
  ## What an action stands for, if it comes from one of these keys. The others stay what they are.
  ## `hasSelected` tells whether the player has selected something without the mouse.
  case action.kind
  of steeringPressed:
    let button = action.key.toButton
    if isTyping or action.key == enterSteers and not hasSelected and button notin steering.held:
      return action.key.toCode
    if action.isRepeated or button in steering.held: return @[] # the controller has its own way
    steering.held.incl button
    @[PlayerAction(kind: gamepadPressed, button: button)]
  of steeringReleased:
    let button = action.key.toButton
    if button notin steering.held: return @[]
    steering.held.excl button
    @[PlayerAction(kind: gamepadReleased, button: button)]
  else: @[action]
