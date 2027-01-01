## What the player does with any device, and how it reaches the game.

import std/[options, times, unicode]
import ../ui/[controls, display]

# --- Keyboard ---
# Which keys reach the game, and as what.
#
# `*` ended the original at once. Here it leads to the first menu, and ends the program there. While
# somebody types it is a letter like others. `&` wrote a picture of the screen to the original's
# folder, and means nothing special now.

type
  SpecialKey* = enum
    ## A key that is not a letter.
    backKey ## goes back by one step; the original does not have it
    escapeKey, backspaceKey, enterKey
    fasterKey, slowerKey ## which no keyboard has, for a finger during a match
  KeyCode* = distinct int32 ## a letter by its number in Unicode, or a special key below 0

const
  ascii = ord(' ') .. ord('~')
  otherLetters = 0xA0 .. int(int32.high) ## what is between has signs for machines
  noCharacter* = '\0' ## for a key that has none of ASCII

func `==`*(one, other: KeyCode): bool {.borrow.}

func `$`*(code: KeyCode): string = $int(code)

func code*(key: SpecialKey): KeyCode = KeyCode(-1 - ord(key))

func code*(letter: Rune): KeyCode = KeyCode(int32(letter))

func code*(letter: char): KeyCode = KeyCode(ord(letter))

func isTypeable*(letter: Rune): bool = int(letter) in ascii or int(letter) in otherLetters
  ## Is it something to write?

func character*(code: KeyCode): char =
  ## The character of a key, for those who only ask for a few of them.
  if int(code) in ascii: char(code)
  elif code in [escapeKey.code, backKey.code]: backCharacter
  elif code == fasterKey.code: fasterCharacter
  elif code == slowerKey.code: slowerCharacter
  else: noCharacter

func toTypedKey*(code: KeyCode): Option[TypedKey] =
  ## What a key means for a text, if anything.
  if code == enterKey.code: some(TypedKey(kind: accepts))
  elif code in [escapeKey.code, backKey.code]: some(TypedKey(kind: givesUp))
  elif code == backspaceKey.code: some(TypedKey(kind: takesLetter))
  elif Rune(code).isTypeable: some(TypedKey(kind: addsLetter, letter: $Rune(code)))
  else: none(TypedKey)

func isQuitting*(code: KeyCode; isTyping: bool): bool = code == '*'.code and not isTyping
  ## Does a key end the game?

# --- What the player does ---
# Whichever device they do it with.

type
  Direction* = enum
    toLeft, toRight, up, down
  Command* = enum
    ## What the player asks for, whatever button or key that is on their device.
    leftCommand, rightCommand, upCommand, downCommand ## go to the next thing in a direction
    actionCommand
      ## a click on what is selected; for some buttons it counts again as long as it lasts, and what
      ## can be dragged is
    alternateCommand ## the same with the right button of the mouse
    doneCommand ## presses the page's Done, wherever that is
    backCommand, mainMenuCommand ## go back by one step, or all the way
    previousPageCommand, nextPageCommand
    topCommand, bottomCommand ## of a column
    speedCommand ## of a match: the next one, and after the fastest the first again
    fasterCommand, slowerCommand
    quitCommand ## goes to the first menu, and from there out of the program
    fullScreenCommand ## or a window
    screenshotCommand
  SteeringKey* = enum
    ## A key that can stand for a command; `steering.nim` tells for which.
    leftSteers, rightSteers, upSteers, downSteers, backspaceSteers,
    pageUpSteers, pageDownSteers, homeSteers, endSteers, deleteSteers,
    ctrlSteers, altSteers, shiftSteers
  StickPosition* = tuple[x, y: float] ## -1 to 1 each
  Touch* = object
    ## A finger on a touch screen.
    x*, y*: int
    isDown*: bool
    isAtEdge*: bool ## It came down at a side of the screen.
    isTaken*: bool ## The system has made a gesture of its own of it.
  Roll* = object
    ## The wheel of the mouse has turned, or two fingers have moved over a trackpad.
    notches*: float ## of a wheel, away from the player if there are less than none
    at*: float ## in seconds since the program began
  WheelTurn* = object
    ## What the wheel means. It depends on the place of the pointer which of the two counts.
    page*: Option[Way] ## where to turn the page, if that is meant
    steps*: int ## by how many to change an amount, less than none if the wheel turns up
  PlayerEventKind* = enum
    mouseEvent, wheelEvent, touchEvent, keyEvent, commandBegun, commandEnded, stickMoved,
    gamepadRemoved, steeringPressed, steeringReleased,
    windowLeft ## for another one
    windowClosed
  PlayerEvent* = object
    case kind*: PlayerEventKind
    of mouseEvent: mouse*: MouseState
    of wheelEvent: roll*: Roll
    of touchEvent: touch*: Touch
    of keyEvent: code*: KeyCode
    of commandBegun, commandEnded: command*: Command
    of stickMoved: stick*: StickPosition
    of gamepadRemoved, windowLeft, windowClosed: discard
    of steeringPressed, steeringReleased:
      key*: SteeringKey
      isRepeated*: bool ## by the system, because the key is held
      isLost*: bool ## It only comes up because the window is no longer the one in front.

const windowCommands* = {quitCommand, fullScreenCommand, screenshotCommand}
  ## These are for the window, and the others for the page.

func toMouse*(mouse: MouseState): PlayerEvent = PlayerEvent(kind: mouseEvent, mouse: mouse)

func begin*(command: Command): PlayerEvent = PlayerEvent(kind: commandBegun, command: command)

func finish*(command: Command): PlayerEvent = PlayerEvent(kind: commandEnded, command: command)

func toKey*(code: KeyCode): PlayerEvent = PlayerEvent(kind: keyEvent, code: code)

func toKey*(key: SpecialKey): PlayerEvent = toKey(key.code)

func toKey*(letter: char): PlayerEvent = toKey(letter.code)

# --- What reaches the game ---
# The mouse, keys and the time that passes.

type
  PlayerInputKind* = enum
    mouseInput, keyInput
    deviceInput ## the player uses another device from now on
    quitInput ## the player wants to go to the first menu, or from there out of the program
    leaveInput ## the player closes the window
  PlayerInput* = object
    case kind*: PlayerInputKind
    of mouseInput: mouse*: MouseState
    of keyInput: code*: KeyCode
    of deviceInput: device*: InputDevice
    of quitInput, leaveInput: discard
  InputSource* = ref object of RootObj
    ## Where the game gets them from: the window with a clock, or a script with its own time.

method time*(source: InputSource): Duration {.base, gcsafe.} =
  ## The time that has passed since some moment.
  raise newException(CatchableError, "there is no clock here")

method next*(source: InputSource; patience: Option[Duration]): Option[PlayerInput]
    {.base, gcsafe.} =
  ## What the player does next. Waits for it, but only for so long if there is an end to the
  ## patience.
  raise newException(CatchableError, "nobody plays")

method letPass*(source: InputSource; time: Duration) {.base, gcsafe.} =
  ## Go on after some time. What the player does meanwhile comes `next`.
  raise newException(CatchableError, "there is no clock here")
