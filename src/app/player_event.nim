## What the player does, whichever device they do it with.

import ../ui/[folder_answer, mouse]
import keyboard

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
    speedCommand ## of a match: the next one
    quitCommand
    fullScreenCommand ## or a window
    pictureCommand ## the sharper picture, or the original's own pixels
    screenshotCommand
  SteeringKey* = enum
    ## A key that can stand for a command; `steering.nim` tells for which.
    leftSteers, rightSteers, upSteers, downSteers, backspaceSteers,
    pageUpSteers, pageDownSteers, homeSteers, endSteers, deleteSteers,
    ctrlSteers, altSteers, shiftSteers
  StickPosition* = tuple[x, y: float] ## -1 to 1 each
  PlayerEventKind* = enum
    mouseEvent, keyEvent, commandBegun, commandEnded, stickMoved, gamepadRemoved, folderEvent,
    steeringPressed, steeringReleased,
    windowLeft ## for another one
  PlayerEvent* = object
    case kind*: PlayerEventKind
    of mouseEvent: mouse*: MouseState
    of keyEvent: code*: uint16
    of commandBegun, commandEnded: command*: Command
    of stickMoved: stick*: StickPosition
    of gamepadRemoved, windowLeft: discard
    of folderEvent: answer*: FolderAnswer
    of steeringPressed, steeringReleased:
      key*: SteeringKey
      isRepeated*: bool ## by the system, because the key is held
      isLost*: bool ## It only comes up because the window is no longer the one in front.

const windowCommands* = {quitCommand, fullScreenCommand, pictureCommand, screenshotCommand}
  ## These are for the window, and the others for the page.

func toMouse*(mouse: MouseState): PlayerEvent = PlayerEvent(kind: mouseEvent, mouse: mouse)

func begin*(command: Command): PlayerEvent = PlayerEvent(kind: commandBegun, command: command)

func finish*(command: Command): PlayerEvent = PlayerEvent(kind: commandEnded, command: command)

func toKey*(code: uint16): PlayerEvent = PlayerEvent(kind: keyEvent, code: code)

func toKey*(key: SpecialKey): PlayerEvent = toKey(uint16(key))
