## What reaches the game from the player: the mouse, keys and the time that passes.

import std/[options, times]
import ../ui/[folder_answer, mouse]

type
  PlayerInputKind* = enum
    mouseInput, keyInput
    leaveInput ## the player closes the window
    folderInput ## they have answered the question for a folder
  PlayerInput* = object
    case kind*: PlayerInputKind
    of mouseInput: mouse*: MouseState
    of keyInput: code*: uint16 ## of `keyboard.nim`
    of leaveInput: discard
    of folderInput: answer*: FolderAnswer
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

method askForFolder*(source: InputSource; start: string): bool {.base, gcsafe.} = false
  ## Let the player choose a folder in a dialog of the system, which begins in one. The answer comes
  ## as an input. False if there is no such dialog.
