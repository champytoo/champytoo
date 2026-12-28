## Which control lies in a direction, for moving without a mouse.

import std/[options, sequtils]
import ../ui/controls
import player_action

const
  sidewaysCost = 3 ## a control straight ahead beats a nearer one off to the side
  mostRowsBetween = 2 ## in a list, that cannot be chosen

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

func findNearest*(controls: seq[Control]; x, y: int): Option[Control] =
  ## The control at a place, or else the one that is closest to it; none if there is none at all.
  result = controls.findAt(x, y)
  if result.isSome: return
  var least = int.high
  for control in controls:
    let (aside, above) = (gap(x, control.x, control.width), gap(y, control.y, control.height))
    let distance = aside * aside + above * above
    if distance < least:
      least = distance
      result = some(control)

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

func isSameSize(one, other: Control): bool =
  ## Areas that are split into rows differ by a pixel.
  abs(one.width - other.width) <= 1 and abs(one.height - other.height) <= 1

func isInColumn(one, other: Control): bool =
  ## Do they look like rows of the same list?
  one.x == other.x and one.width == other.width and one.isSameSize(other)

func findAgain*(controls: seq[Control]; before: Control): Option[Control] =
  ## What is where a control was on another page. If nothing is, because the list is shorter here,
  ## that is the last entry of the list.
  let (x, y) = before.middle
  result = controls.findAt(x, y)
  if result.isSome: return
  for control in controls:
    if control.isSameSize(before): result = some(control)
  if result.isNone: result = controls.findNearest(x, y)

func findEnd*(controls: seq[Control]; start: Control; direction: Direction): Control =
  ## The last row up or down, in the column of a list that has the start in it.
  result = start
  while true:
    var next = none(Control)
    for control in controls:
      if not control.isInColumn(start): continue
      let step = if direction == up: result.y - control.y else: control.y - result.y
      if step notin 1 .. (mostRowsBetween + 1) * (start.height + 1): continue
      if next.isNone or abs(next.get.y - result.y) > step: next = some(control)
    if next.isNone: return
    result = next.get

func isBeside(one, other: Control): bool =
  ## Are they in the same row?
  one.middle.y in other.y ..< other.y + other.height or
    other.middle.y in one.y ..< one.y + one.height

func isInList*(controls: seq[Control]; control: Control): bool =
  ## Is it one of several rows with entries of a list, or with something beside those?
  let isRow = control.isEntry or controls.anyIt(it.isEntry and it.isBeside(control))
  isRow and (controls.findEnd(control, up) != control or controls.findEnd(control, down) != control)

func isBeyond(control, start: Control; direction: Direction): bool =
  ## Does it begin only where the start ends?
  case direction
  of toLeft: control.x + control.width <= start.x
  of toRight: control.x >= start.x + start.width
  of up: control.y + control.height <= start.y
  of down: control.y >= start.y + start.height

func findOutside(controls: seq[Control]; start: Control; direction: Direction): Option[Control] =
  ## What lies beyond the end of a row or a column. What is above or below a list is not beside it,
  ## and the other columns are not below this one.
  let rows = controls.filterIt(it.isSameSize(start))
  let (top, bottom) = (min(rows.mapIt(it.y)), max(rows.mapIt(it.y + it.height)))
  let outside = controls.filterIt(it.isBeyond(start, direction) and (
    if direction in {up, down}: it.x == start.x or not (it.isEntry and it.isSameSize(start))
    else: it.middle.y in top ..< bottom))
  outside.findNext(start.middle.x, start.middle.y, direction)

func findOtherEnd(row: seq[Control]; start: Control; direction: Direction): Control =
  ## The first in a row for who goes to the right, and the last for who goes to the left.
  result = start
  for control in row:
    let isFurther = if direction == toLeft: control.middle.x > result.middle.x
                    else: control.middle.x < result.middle.x
    if isFurther: result = control

func findNextInList*(controls: seq[Control]; start: Control; direction: Direction): Control =
  ## The next row or column of a list, or else what lies beyond its end. If nothing does, the list
  ## begins again at the other end.
  let isAlong = direction in {up, down}
  let line = controls.filterIt(if isAlong: it.isInColumn(start) else: it.isBeside(start))
  let next = if isAlong and controls.findEnd(start, direction) == start: none(Control)
             else: line.findNext(start.middle.x, start.middle.y, direction)
  if next.isSome: return next.get
  let outside = controls.findOutside(start, direction)
  if outside.isSome: outside.get
  elif isAlong: controls.findEnd(start, if direction == up: down else: up)
  else: line.findOtherEnd(start, direction)
