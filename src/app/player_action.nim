## What the player does, whichever device they do it with.

import ../ui/[folder_answer, mouse]
import keyboard

type
  Direction* = enum
    toLeft, toRight, up, down
  GamepadButton* = enum
    ## Named by the place where an Xbox controller has them.
    padA, padB, padX, padY, padStart, padLeft, padRight, padUp, padDown,
    padL1, padR1, padL2, padR2
  StickPosition* = tuple[x, y: float] ## -1 to 1 each
  PlayerActionKind* = enum
    mouseAction, keyAction, gamepadPressed, gamepadReleased, stickMoved, gamepadRemoved,
    fullscreenAction, switchPictureAction, savePictureAction, leaveAction,
    folderAction
  PlayerAction* = object
    case kind*: PlayerActionKind
    of mouseAction: mouse*: MouseState
    of keyAction: code*: uint16
    of gamepadPressed, gamepadReleased: button*: GamepadButton
    of stickMoved: stick*: StickPosition
    of gamepadRemoved, fullscreenAction, switchPictureAction, savePictureAction, leaveAction:
      discard
    of folderAction: answer*: FolderAnswer

func toMouse*(mouse: MouseState): PlayerAction = PlayerAction(kind: mouseAction, mouse: mouse)

func toKey*(code: uint16): PlayerAction = PlayerAction(kind: keyAction, code: code)

func toKey*(key: SpecialKey): PlayerAction = toKey(uint16(key))
