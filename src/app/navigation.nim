## Which control lies in a direction, for moving without a mouse.

import std/[options, sequtils]
import ../ui/controls
import player_input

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

func isBeyond(control, start: Control; direction: Direction): bool =
  ## Does it begin only where the start ends?
  case direction
  of toLeft: control.x + control.width <= start.x
  of toRight: control.x >= start.x + start.width
  of up: control.y + control.height <= start.y
  of down: control.y >= start.y + start.height

func isBeside(one, other: Control): bool =
  ## Are they in the same row?
  one.middle.y in other.y ..< other.y + other.height or
    other.middle.y in one.y ..< one.y + one.height

func gapBetween(start, size, otherStart, otherSize: int): int =
  ## How far two stretches along one axis are from each other; 0 if they touch.
  max(0, max(otherStart - (start + size), start - (otherStart + otherSize)))

func gaps(one, other: Control; direction: Direction): tuple[ahead, aside: int] =
  ## How far one is from the other in a direction, and to the side of that.
  let (across, down) = (gapBetween(one.x, one.width, other.x, other.width),
                        gapBetween(one.y, one.height, other.y, other.height))
  if direction in {toLeft, toRight}: (across, down) else: (down, across)

func findClosest(controls: seq[Control]; start: Control; direction: Direction): Option[Control] =
  ## The one that is the least way from the start. Of several the one whose middle is closest wins.
  result = none(Control)
  var least = (int.high, int.high)
  for control in controls:
    let (ahead, aside) = start.gaps(control, direction)
    let offMiddle = if direction in {toLeft, toRight}: abs(control.middle.y - start.middle.y)
                    else: abs(control.middle.x - start.middle.x)
    let way = (ahead + sidewaysCost * aside, offMiddle)
    if way < least: (least, result) = (way, some(control))

func isMoreAhead(control, start: Control; direction: Direction): bool =
  ## Is it at least as far away in the direction as to the side of that?
  let (ahead, aside) = start.gaps(control, direction)
  aside <= ahead

func findNext*(controls: seq[Control]; start: Control; direction: Direction): Option[Control] =
  ## The control to go to from another one, or from a place, which has no size. To the left and the
  ## right lies what is in the same row, or else what is at least as far to that side as it is above
  ## or below.
  let beyond = controls.filterIt(it.isBeyond(start, direction))
  if direction in {up, down}: return beyond.findClosest(start, direction)
  let row = beyond.filterIt(it.isBeside(start))
  if row.len > 0: return row.findClosest(start, direction)
  beyond.filterIt(it.isMoreAhead(start, direction)).findClosest(start, direction)

func isAsWide(one, other: Control): bool = abs(one.width - other.width) <= 1
  ## Areas that are split into columns differ by a pixel, and rows do too.

func isAlike(one, other: Control): bool =
  ## Can they be rows of the same list? Its entries need not have the same width.
  abs(one.height - other.height) <= 1 and
    (one.isEntry and other.isEntry or one.isAsWide(other))

func isInColumn(one, other: Control): bool =
  ## Do they look like rows of the same list, one below the other?
  one.isAlike(other) and one.x == other.x and
    (one.width == other.width or one.isEntry and other.isEntry)

func findAgain*(controls: seq[Control]; before: Control): Option[Control] =
  ## What is where a control was on another page. If nothing is, because the list is shorter here,
  ## that is the last entry of the list.
  let (x, y) = before.middle
  result = controls.findAt(x, y)
  if result.isSome: return
  for control in controls:
    if control.isAlike(before): result = some(control)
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

func isInList*(controls: seq[Control]; control: Control): bool =
  ## Is it one of several rows with entries of a list, or with something beside those?
  let isRow = control.isEntry or controls.anyIt(it.isEntry and it.isBeside(control))
  isRow and (controls.findEnd(control, up) != control or controls.findEnd(control, down) != control)

func findOutside(controls: seq[Control]; start: Control; direction: Direction): Option[Control] =
  ## What lies beyond the end of a row or a column. What is above or below a list is not beside it,
  ## and the other columns are not below this one. The next column can be shorter.
  let rows = controls.filterIt(it.isAlike(start))
  let (top, bottom) = (min(rows.mapIt(it.y)), max(rows.mapIt(it.y + it.height)))
  func isOutside(control: Control): bool =
    if direction in {up, down}: return control.x == start.x or
      not (control.isEntry and control.isAlike(start))
    let isNextColumn = control.isAlike(start) and control.isAsWide(start)
    control.middle.y in top ..< bottom and (isNextColumn or control.isMoreAhead(start, direction))
  controls.filterIt(it.isBeyond(start, direction) and it.isOutside).findClosest(start, direction)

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
             else: line.filterIt(it.isBeyond(start, direction)).findClosest(start, direction)
  if next.isSome: return next.get
  let outside = controls.findOutside(start, direction)
  if outside.isSome: outside.get
  elif isAlong: controls.findEnd(start, if direction == up: down else: up)
  else: line.findOtherEnd(start, direction)
