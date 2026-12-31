## What can be clicked on a page, and how the player leaves it with a key.

import std/[algorithm, options]
import ../ui/[areas, controls, display, page, page_parts]
import player_input

# --- Targets ---

type
  PageKind* = enum
    ## Pages that a click on a name opens, on top of the page with the name.
    clubPages, playerPages, managerPages
  OpenPages* = array[PageKind, int] ## how many of each kind there are on top of each other
  Clickables* = object
    targets: seq[Target] ## in the order of their numbers
    goals: seq[int] ## of what is dragged now, if only some targets are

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
    if (target.isHint or not onlyHints) and target.area.covers(x, y): return some(target)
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
  clickables.goals = ranges.goals
  clickables.rest(ranges.stopped, isResting = true)
  clickables.rest(ranges.woken, isResting = false)

func endDragging*(clickables: var Clickables; ranges: DragRanges) =
  clickables.goals = @[]
  clickables.rest(ranges.stopped, isResting = false)
  clickables.rest(ranges.woken, isResting = true)

func reachableArea(target: Target): Area =
  ## Where somebody without a mouse goes. Things can land so close to each other that they overlap,
  ## so it is only the middle half of that.
  if target.landing.isNone: return target.area
  let landing = target.landing.get
  let width = landing.width div 2
  area(landing.x + landing.width div 2 - width div 2, landing.y, width, landing.height)

func listControls*(clickables: Clickables; open: OpenPages): seq[Control] =
  ## What somebody without a mouse can go to.
  result = @[]
  for target in clickables.listAwake(open):
    if clickables.goals.len > 0 and target.number notin clickables.goals: continue
    let area = target.reachableArea
    result.add Control(number: target.number, x: area.x, y: area.y, width: area.width,
                       height: area.height, turnings: target.turnings,
                       sideways: target.sideways, counters: target.counters,
                       amount: target.amount, isEntry: target.isEntry,
                       isDraggable: target.isDraggable, repeats: target.repeats,
                       hasTwoWays: target.hasTwoWays, landing: target.landing)

func pages*(target: Target): set[PageKind] =
  ## Which pages belong to the names on a target.
  result = {}
  if target.club.isSome: result.incl clubPages
  if target.player.isSome: result.incl playerPages
  if target.manager.isSome: result.incl managerPages

# --- Ways back ---
# How the player leaves a page with a key: with `Done`, to the front menu at once, or by one step.

type
  WaysBack* = object
    ## Where the player can go back to from the page that is shown.
    button*: Option[int] ## see `back` of a page
    canJump*: bool ## to the front menu, with the Escape key
    endsProgram*: bool ## as the page says
  WentBack* = object of CatchableError
    ## Raised where the game waits, when the player jumps to the front menu.

func findWays*(page: Page; canJump: bool): WaysBack =
  WaysBack(button: page.back, canJump: canJump, endsProgram: page.endsProgram)

func pressesDone*(ways: WaysBack; key: Option[KeyCode]; clickables: Clickables;
                  open: OpenPages): bool =
  ## The Enter key is the same as `Done`. Whoever presses it again and again, so that the days go
  ## by, should not decide anything by accident. So it does nothing where the player has to choose,
  ## and where `Cancel` or the end of the program has that place.
  key == some(enterKey.code) and not ways.endsProgram and ways.button != some(doneTarget) and
    clickables.find(doneTarget, open).isSome

proc jump*(ways: WaysBack; key: Option[KeyCode]) =
  ## Leave all pages above the front menu, if that is what a key means.
  if key == some(escapeKey.code) and ways.canJump:
    raise newException(WentBack, "the player has gone back to the front menu")

func findStep*(ways: WaysBack; key: Option[KeyCode]; clickables: Clickables; open: OpenPages;
               isVisiting: bool): Option[int] =
  ## The button that leads one step back, if a key asks for that and there is one: many pages only
  ## lead on. `Done` leads back from those that the player has opened.
  if key notin [some(escapeKey.code), some(backKey.code)]: none(int)
  elif ways.button.isSome: ways.button
  elif isVisiting and clickables.find(doneTarget, open).isSome: some(doneTarget)
  else: none(int)
