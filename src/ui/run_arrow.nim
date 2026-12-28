## A dashed line from a player to where he runs, with a cross at its end.
##
## It goes from the middle of one area to that of another, and ends where it reaches the edge.

import std/math
import page

type
  Edges = object
    ## The first and last pixel of an area each way, and its middle.
    left, top, right, bottom, x, y: int
  Line = object
    x, y, toX, toY: int

const
  margin = 4 ## between a player and his line
  apart = 3 ## how far two lines up and down the same column are from its middle
  dashPeriod = 10
  dashLength = 6
  crossSize = 2
  slopeScale = 100 ## the original counts slopes in hundredths

func edges(area: Area): Edges =
  Edges(left: area.x, top: area.y, right: area.x + area.width - 1, bottom: area.y + area.height - 1,
        x: area.x + area.width div 2, y: area.y + area.height div 2)

func planLine(start, target: Edges): Line =
  ## Where the line begins, and where it would end in the middle of its target.
  result = Line(x: start.x, y: start.y, toX: target.x, toY: target.y)
  let (above, below) = (start.top - margin, start.bottom + margin)
  if target.y == start.y: # past the names, on one side to the right and on the other to the left
    let level = if start.x < target.x: above elif start.x > target.x: below else: start.y
    result.y = level
    result.toY = level
  else: result.y = if target.y < start.y: above else: below
  if target.x == start.x:
    let shift = apart * sgn(result.toY - result.y)
    result.x += shift
    result.toX += shift

func addDot(page: var Page; x, y, distance: int) =
  ## One pixel of the line, if it is not in a gap. `distance` is that from the start.
  if distance mod dashPeriod < dashLength: page.addLine(x, y, x, y, green)

func isBeside(edges: Edges; y: int): bool = y in edges.top - margin .. edges.bottom + margin

func followStraight(page: var Page; line: Line; target: Edges): tuple[x, y: int] =
  ## Draw a line along one axis, and return where it ends.
  let isUpright = line.toX == line.x
  result = (line.x, line.y)
  while true:
    if isUpright: result.y += (if line.y < line.toY: 1 else: -1)
    else: result.x += (if line.x < line.toX: 1 else: -1)
    page.addDot(result.x, result.y, abs(result.x - line.x) + abs(result.y - line.y))
    if (if isUpright: target.isBeside(result.y) else: result.x == line.toX): return

func followSlope(page: var Page; line: Line; target: Edges): tuple[x, y: int] =
  ## Draw a line in any other direction, and return where it ends.
  let slope = slopeScale * (line.toY - line.y) div (line.toX - line.x)
  func rise(x: int): int = slope * x div slopeScale
  func distance(x, y: int): int =
    int(sqrt(float((x - line.x) * (x - line.x) + (y - line.y) * (y - line.y))))
  let stepX = if line.x < line.toX: 1 else: -1
  let stepY = if line.y < line.toY: 1 else: -1
  var (x, y) = (line.x, line.y)
  while true:
    x += stepX
    let level = line.y + rise(x) - rise(line.x)
    if y == level: page.addDot(x, y, distance(x, y))
    while y != level:
      y += stepY
      page.addDot(x, y, distance(x, y))
    if x in target.left - margin .. target.right - margin and target.isBeside(y): break
  (x, y)

func addRunArrow*(page: var Page; start, target: Area) =
  ## Draw the line from one area to another.
  let line = planLine(start.edges, target.edges)
  if line.x == line.toX and line.y == line.toY: return
  let isStraight = line.x == line.toX or line.y == line.toY
  let (x, y) = if isStraight: page.followStraight(line, target.edges)
               else: page.followSlope(line, target.edges)
  page.addLine(x - crossSize, y + crossSize, x + crossSize, y - crossSize, gold)
  page.addLine(x - crossSize, y - crossSize, x + crossSize, y + crossSize, gold)
