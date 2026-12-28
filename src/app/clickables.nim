## What can be clicked on a page, and what a click at some place means.

import std/[algorithm, options]
import ../ui/[areas, controls, display, page]

type
  PageKind* = enum
    ## Pages that a click on a name opens, on top of the page with the name.
    clubPages, playerPages, managerPages
  OpenPages* = array[PageKind, int] ## how many of each kind there are on top of each other
  Clickables* = object
    targets: seq[Target] ## in the order of their numbers

const mostOpenPages = 2 ## of a kind; then its names cannot be clicked any more

func add*(clickables: var Clickables; target: Target) =
  ## A target takes the place of an earlier one with the same number.
  let place = clickables.targets.lowerBound(target, proc (one, other: Target): int =
    cmp(one.number, other.number))
  if place < clickables.targets.len and clickables.targets[place].number == target.number:
    clickables.targets[place] = target
  else: clickables.targets.insert(target, place)

func canOpen(target: Target; open: OpenPages): bool =
  not (target.club.isSome and open[clubPages] >= mostOpenPages or
       target.player.isSome and open[playerPages] >= mostOpenPages or
       target.manager.isSome and open[managerPages] >= mostOpenPages)

iterator listAwake(clickables: Clickables; open: OpenPages): Target =
  ## Those that count now.
  for target in clickables.targets:
    if not target.isResting and target.canOpen(open): yield target

func find*(clickables: Clickables; number: int; open: OpenPages): Option[Target] =
  ## The target with this number, if it counts now.
  for target in clickables.listAwake(open):
    if target.number == number: return some(target)
  none(Target)

func findAt*(clickables: Clickables; x, y: int; open: OpenPages;
             onlyHints = false): Option[Target] =
  ## What is at a place of the page. If that are several, the lowest number counts.
  for target in clickables.listAwake(open):
    let area = target.area
    if (target.isHint or not onlyHints) and x in area.x ..< area.x + area.width and
        y in area.y ..< area.y + area.height:
      return some(target)
  none(Target)

func onlyTarget*(clickables: Clickables; open: OpenPages): Option[Target] =
  ## The target of a page that has but one.
  result = none(Target)
  for target in clickables.listAwake(open):
    if result.isSome: return none(Target)
    result = some(target)

func isDraggable*(clickables: Clickables; number: int): bool =
  for target in clickables.targets:
    if target.number == number: return target.isDraggable
  false

func rest(clickables: var Clickables; range: Slice[int]; isResting: bool) =
  for target in clickables.targets.mitems:
    if target.number in range: target.isResting = isResting

func beginDragging*(clickables: var Clickables; ranges: DragRanges) =
  ## Let those count that only do so while something is dragged, and not those that do else.
  clickables.rest(ranges.stopped, isResting = true)
  clickables.rest(ranges.woken, isResting = false)

func endDragging*(clickables: var Clickables; ranges: DragRanges) =
  clickables.rest(ranges.stopped, isResting = false)
  clickables.rest(ranges.woken, isResting = true)

func listControls*(clickables: Clickables; open: OpenPages): seq[Control] =
  ## What somebody without a mouse can go to.
  result = @[]
  for target in clickables.listAwake(open):
    let area = target.area
    result.add Control(number: target.number, x: area.x, y: area.y, width: area.width,
                       height: area.height, turning: target.turning, isEntry: target.isEntry,
                       repeats: target.repeats)

func pages*(target: Target): set[PageKind] =
  ## Which pages belong to the names on a target.
  result = {}
  if target.club.isSome: result.incl clubPages
  if target.player.isSome: result.incl playerPages
  if target.manager.isSome: result.incl managerPages
