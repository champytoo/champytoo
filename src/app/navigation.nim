## Which control lies in a direction, for moving without a mouse.

import std/options
import ../ui/controls
import player_action

const sidewaysCost = 3 ## a control straight ahead beats a nearer one off to the side

func covers(control: Control; x, y: int): bool =
  x in control.x ..< control.x + control.width and y in control.y ..< control.y + control.height

func findAt*(controls: seq[Control]; x, y: int): Option[Control] =
  ## The control that a click at a place would count for.
  for control in controls:
    if control.covers(x, y): return some(control)
  none(Control)

func gap(place, start, size: int): int =
  ## How far a place is from a stretch along one axis; 0 inside it.
  max(0, max(start - place, place - (start + size - 1)))

func cost(control: Control; x, y: int; direction: Direction): Option[int] =
  ## How far away a control is in a direction, or none if it is not in that direction.
  let middle = control.middle
  let ahead = case direction
    of toLeft: x - middle.x
    of toRight: middle.x - x
    of up: y - middle.y
    of down: middle.y - y
  let aside = case direction
    of toLeft, toRight: gap(y, control.y, control.height)
    of up, down: gap(x, control.x, control.width)
  if ahead <= 0 or control.covers(x, y): none(int) else: some(ahead + sidewaysCost * aside)

func findNext*(controls: seq[Control]; x, y: int; direction: Direction): Option[Control] =
  ## The control to go to from a place in a direction.
  var lowest = int.high
  result = none(Control)
  for control in controls:
    let cost = control.cost(x, y, direction)
    if cost.isSome and cost.get < lowest:
      lowest = cost.get
      result = some(control)
