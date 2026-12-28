## Whether the player uses the mouse now, or the controller or the keys that stand for it.
##
## Something is only selected, and glows, for who uses the controller. When they only move the mouse
## to go to another window, that must not be lost.

import std/options
import ../ui/mouse
import controller, player_event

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
    of keyEvent, commandEnded, folderEvent, steeringPressed, steeringReleased: discard
