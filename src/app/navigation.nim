## Which control lies in a direction, for moving without a mouse.

import std/[options, sequtils]
import ../ui/controls
from ../ui/areas import covers
import player_input

const
  sidewaysCost = 3 ## a control straight ahead beats a nearer one off to the side
  mostRowsBetween = 2 ## in a list, that cannot be chosen
  mostOverlap = 1 ## pixels, as rows whose heights were rounded can lie over each other
  hardlyFurther = 4 ## pixels, as boxes beside each other do not all have the same width

type Lean* = Option[Direction]
  ## Where the player has gone before, across the direction of now. Of two controls that are as
  ## close as each other, the one on that side counts.

func find*(controls: seq[Control]; number: int): Option[Control] =
  for control in controls:
    if control.number == number: return some(control)
  none(Control)

func findAt*(controls: seq[Control]; x, y: int): Option[Control] =
  ## The control that a click at a place would count for.
  for control in controls:
    if control.area.covers(x, y): return some(control)
  none(Control)

func findSteps*(controls: seq[Control]; x, y: int): Steps =
  ## What can be changed at a place: an amount, also between its two buttons, or the choices of a
  ## button. None if there is nothing.
  for control in controls:
    if control.steps[goesBack] != some(control.number): continue
    let last = controls.find(control.steps[goesOn].get(control.number))
    if last.isSome and x in control.x ..< last.get.x + last.get.width and
        y in control.y ..< control.y + control.height:
      return control.steps
  default(Steps)

func isAcross*(control, other: Control): bool =
  ## Does it reach from one side of the other to its other side, or further?
  control.x <= other.x and control.x + control.width >= other.x + other.width

func narrowed*(control, other: Control): Control =
  ## Only the part of a control that is above or below the other one.
  result = control
  (result.area.x, result.area.width) = (other.x, other.width)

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

func isBeyond*(control, start: Control; direction: Direction): bool =
  ## Does it begin only where the start ends?
  case direction
  of toLeft: control.x + control.width <= start.x + mostOverlap
  of toRight: control.x + mostOverlap >= start.x + start.width
  of up: control.y + control.height <= start.y + mostOverlap
  of down: control.y + mostOverlap >= start.y + start.height

func isBeside(one, other: Control): bool =
  ## Are they in the same row?
  one.middle.y in other.y ..< other.y + other.height or
    other.middle.y in one.y ..< one.y + one.height

func amountsBeside*(controls: seq[Control]; control: Control): seq[Steps] =
  ## All amounts in the row of a button that changes one of them.
  result = @[]
  if not control.changesAmount: return
  for other in controls:
    if other.changesAmount and other.isBeside(control) and other.steps notin result:
      result.add other.steps

func gapBetween(start, size, otherStart, otherSize: int): int =
  ## How far two stretches along one axis are from each other; 0 if they touch.
  max(0, max(otherStart - (start + size), start - (otherStart + otherSize)))

func gaps(one, other: Control; direction: Direction): tuple[ahead, aside: int] =
  ## How far one is from the other in a direction, and to the side of that.
  let (across, down) = (gapBetween(one.x, one.width, other.x, other.width),
                        gapBetween(one.y, one.height, other.y, other.height))
  if direction in {toLeft, toRight}: (across, down) else: (down, across)

func isTowards(control, start: Control; lean: Lean): bool =
  ## Does its middle lie on that side?
  if lean.isNone: return false
  case lean.get
  of toLeft: control.middle.x < start.middle.x
  of toRight: control.middle.x > start.middle.x
  of up: control.middle.y < start.middle.y
  of down: control.middle.y > start.middle.y

func findClosest(controls: seq[Control]; start: Control; direction: Direction;
                 lean = none(Direction)): Option[Control] =
  ## The one that is the least way from the start. Of several the one whose middle is closest wins.
  func way(control: Control): tuple[distance, offMiddle: int] =
    let (ahead, aside) = start.gaps(control, direction)
    let offMiddle = if direction in {toLeft, toRight}: abs(control.middle.y - start.middle.y)
                    else: abs(control.middle.x - start.middle.x)
    (ahead + sidewaysCost * aside, offMiddle)
  if controls.len == 0: return none(Control)
  var closest = controls[0]
  for control in controls:
    if control.way < closest.way: closest = control
  let least = closest.way
  for control in controls:
    let (distance, offMiddle) = control.way
    if distance == least.distance and offMiddle <= least.offMiddle + hardlyFurther and
        control.isTowards(start, lean): return some(control)
  some(closest)

func isMoreAhead(control, start: Control; direction: Direction): bool =
  ## Is it at least as far away in the direction as to the side of that?
  let (ahead, aside) = start.gaps(control, direction)
  aside <= ahead

func findNext*(controls: seq[Control]; start: Control; direction: Direction;
               lean = none(Direction)): Option[Control] =
  ## The control to go to from another one, or from a place, which has no size. To the left and the
  ## right lies what is in the same row, or else what is at least as far to that side as it is above
  ## or below.
  let beyond = controls.filterIt(it.isBeyond(start, direction))
  if direction in {up, down}: return beyond.findClosest(start, direction, lean)
  let row = beyond.filterIt(it.isBeside(start))
  if row.len > 0: return row.findClosest(start, direction, lean)
  beyond.filterIt(it.isMoreAhead(start, direction)).findClosest(start, direction, lean)

func findOtherEnd(row: seq[Control]; start: Control; direction: Direction): Control =
  ## The first in a row for who goes to the right, and the last for who goes to the left.
  result = start
  for control in row:
    let isFurther = if direction == toLeft: control.middle.x > result.middle.x
                    else: control.middle.x < result.middle.x
    if isFurther: result = control

func findAcross*(controls: seq[Control]; start: Control; direction: Direction;
                 lean = none(Direction)): Option[Control] =
  ## Where one comes in again who leaves the screen, as nothing is there any more: at the other end
  ## of the same row, or below the last row and above the first one in the row at the other end,
  ## where it is closest.
  if controls.len == 0: return none(Control)
  if direction in {toLeft, toRight}:
    let otherEnd = controls.filterIt(it.isBeside(start)).findOtherEnd(start, direction)
    return if otherEnd == start: none(Control) else: some(otherEnd)
  var last = controls[0]
  for control in controls:
    let isFurther = if direction == down: control.y < last.y
                    else: control.y + control.height > last.y + last.height
    if isFurther: last = control
  controls.filterIt(it.isBeside(last)).findClosest(start, direction, lean)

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

func findOutside(controls: seq[Control]; start: Control; direction: Direction;
                 lean: Lean): Option[Control] =
  ## What lies beyond the end of a row or a column. What is above or below a list is not beside it,
  ## and the other columns are not below this one. The next column can be shorter.
  let rows = controls.filterIt(it.isAlike(start))
  let (top, bottom) = (min(rows.mapIt(it.y)), max(rows.mapIt(it.y + it.height)))
  func isOutside(control: Control): bool =
    if direction in {up, down}: return control.x == start.x or
      not (control.isEntry and control.isAlike(start))
    let isNextColumn = control.isAlike(start) and control.isAsWide(start)
    control.middle.y in top ..< bottom and (isNextColumn or control.isMoreAhead(start, direction))
  controls.filterIt(it.isBeyond(start, direction) and it.isOutside)
    .findClosest(start, direction, lean)

func findOnNextPage*(controls: seq[Control]; before: Control;
                     direction: Direction): Option[Control] =
  ## Where one comes in who has gone left or right to another page of a list: the near end of the
  ## same row, or of the last one if the list is shorter here.
  let isLongEnough = controls.anyIt(it.isEntry and it.isBeside(before))
  let start = if isLongEnough: some(before) else: controls.findAgain(before)
  if start.isNone: return none(Control)
  let row = controls.filterIt(it.isBeside(start.get))
  some(row.findOtherEnd(row[0], direction))

func findNextInList*(controls: seq[Control]; start: Control; direction: Direction;
                     lean = none(Direction)): Option[Control] =
  ## The next row or column of a list, or else what lies beyond its end. If nothing does, a row
  ## begins again at its other end. A column only does if nothing is beyond that end either: else
  ## there is none here, and the screen begins again.
  let isAlong = direction in {up, down}
  let line = controls.filterIt(if isAlong: it.isInColumn(start) else: it.isBeside(start))
  if not isAlong or controls.findEnd(start, direction) != start:
    result = line.filterIt(it.isBeyond(start, direction)).findClosest(start, direction)
    if result.isSome: return
  result = controls.findOutside(start, direction, lean)
  if result.isSome: return
  if not isAlong: return some(line.findOtherEnd(start, direction))
  let back = if direction == up: down else: up
  let otherEnd = controls.findEnd(start, back)
  if controls.findOutside(otherEnd, back, lean).isNone: result = some(otherEnd)
