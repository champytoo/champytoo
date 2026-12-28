## Whether somebody with a controller finds their way on a page: each direction has to lead there,
## and everything has to be found.

import std/[options, strutils]
import app/[controller, player_event]
import ui/[controls, mouse]

const ways = [(leftCommand, "left"), (rightCommand, "right"), (upCommand, "up"),
              (downCommand, "down")]

proc press(page: ShownPage; start: Control; command: Command): Control =
  ## Where a direction leads to from something on the page.
  var (controller, screen) = (Controller(), Screen(page: page))
  (screen.mouse.x, screen.mouse.y) = start.middle
  for event in controller.press(screen, command): screen.mouse = event.mouse
  controller.findSelected(screen).get

func isStraight(start, goal: Control; command: Command): bool =
  ## Is the goal more to the side of this direction than to any other? One in the same row or column
  ## can also be the other end of that, and the next column of a list can be shorter than this one.
  let (across, down) = (goal.middle.x - start.middle.x, goal.middle.y - start.middle.y)
  let isInRow = abs(down) * 2 < max(start.height, goal.height)
  let isInColumn = start.x == goal.x
  let isNextColumn = abs(start.width - goal.width) <= 1 and abs(start.height - goal.height) <= 1
  case command
  of leftCommand: isInRow or isNextColumn and across < 0 or -across >= abs(down)
  of rightCommand: isInRow or isNextColumn and across > 0 or across >= abs(down)
  of upCommand: isInColumn or down < 0
  else: isInColumn or down > 0

func describe(control: Control): string =
  "$# ($#, $#, $# x $#)" % [$control.number, $control.x, $control.y, $control.width,
                            $control.height]

proc findLost*(page: ShownPage): seq[string] =
  ## Which directions lead elsewhere, and what cannot be reached from the first thing on the page.
  result = @[]
  if page.controls.len == 0: return
  var reached = @[page.controls[0]]
  var place = 0
  while place < reached.len:
    let start = reached[place]
    for (command, name) in ways:
      let goal = page.press(start, command)
      if goal != start and not isStraight(start, goal, command):
        result.add name & " from " & start.describe & " leads to " & goal.describe
      if goal notin reached: reached.add goal
    inc place
  for control in page.controls:
    if control notin reached: result.add "nothing leads to " & control.describe
