## The picture of the pitch, with each player at his place and an arrow to where he runs.

import std/[math, options]
import ../sim/games
import ../sim/teams/lineups
import names, page

# --- Run arrow ---
# A dashed line from a player to where he runs, with a cross at its end.
#
# It goes from the middle of one area to that of another, and ends where it reaches the edge.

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

func addRunArrow(page: var Page; start, target: Area) =
  ## Draw the line from one area to another.
  let line = planLine(start.edges, target.edges)
  if line.x == line.toX and line.y == line.toY: return
  let isStraight = line.x == line.toX or line.y == line.toY
  let (x, y) = if isStraight: page.followStraight(line, target.edges)
               else: page.followSlope(line, target.edges)
  page.addLine(x - crossSize, y + crossSize, x + crossSize, y - crossSize, gold)
  page.addLine(x - crossSize, y - crossSize, x + crossSize, y + crossSize, gold)

# --- Pitch ---
# The picture of the pitch, with each player at his place and an arrow to his run.
#
# `formations.nim` explains the places. If the middle of a line is free, the four others share it.

type PitchTargets* = object
  ## The first targets for places, where a player is dropped, and for the players themselves.
  place*, player*: int

const
  pitchArea = area(328, 10, 303, 431)
  rowCount = 18
  middleColumn = 2
  firstRows = [14, 12, 9, 6, 3, 0] ## of each line of places, from the back
  lastRow = 15 ## of the line at the back
  goalRow = 16
  goalMargin = 8
  lineMargin = 15
  mostHeight = 25 ## of a player: two rows of text
  even = [1, 1, 1, 1, 1]
  withoutMiddle = [1, 1, 0, 1, 1]

func lineOf(place: int): int = (place - 1) div lineWidth
  ## Which line a place is in, from the back.

func columnOf(place: int): int = (place - 1) mod lineWidth

func placeArea(place: int; weights: array[lineWidth, int]): Area =
  ## The area of a place, with the columns shared out by weights. It reaches from the middle of the
  ## first row of its line to the next line.
  let columns = pitchArea.across.split(weights)
  let rows = pitchArea.down.split(rowCount)
  if place == goalPlace:
    return area(columns[middleColumn].start, rows[goalRow].start + goalMargin,
                columns[middleColumn].size, rows[goalRow].size + rows[goalRow + 1].size)
  let line = place.lineOf
  let first = firstRows[line]
  let half = rows[first].size div 2
  var height = half
  if line == 0:
    for row in first + 1 .. lastRow: height += rows[row].size
  else:
    let next = firstRows[line - 1]
    for row in first + 1 ..< next: height += rows[row].size
    height += rows[next].size div 2
  let column = columns[place.columnOf]
  area(column.start, rows[first].start + half + lineMargin, column.size, height)

func playerArea(place: int; weights: array[lineWidth, int]): Area =
  ## The part of a place that a player takes up.
  let area = placeArea(place, weights)
  let unused = max(0, (area.height - mostHeight + 1) div 2)
  area(area.x, area.y + unused, area.width, area.height - 2 * unused)

func chooseWeights(lineup: Lineup; place: int): array[lineWidth, int] =
  ## How the line of a place is shared out. Only every other line closes up around a free middle.
  if place == goalPlace or place.columnOf == middleColumn or place.lineOf mod 2 == 0: return even
  let center = place.lineOf * lineWidth + middleColumn + 1
  if lineup.hasSomeoneAt(center): even else: withoutMiddle

func addRun(page: var Page; lineup: Lineup; number: int) =
  ## An arrow from a player to where he runs.
  let (place, run) = (lineup.club.shirts[number].place, lineup.club.shirts[number].run)
  if place == run: return
  let weights = lineup.chooseWeights(place)
  let isInMiddle = run == goalPlace or run.columnOf == middleColumn
  page.addRunArrow(playerArea(place, weights), playerArea(run, if isInMiddle: even else: weights))

func addPlayer(page: var Page; game: Game; lineup: Lineup; number: int; area: Area) =
  ## The number and the name of a player at his place.
  let isInjured = game.players[lineup.club.shirts[number].wearer.get].daysInjured != 0
  let name = describeWearer(lineup.club, game.players, number, lineup.shirtsInUse)
  page.writeRow(area, $number, 0, 2, style(tiny, softYellow))
  page.writeRow(area, name, 1, 2, style(tiny, if isInjured: paleGray else: silver))

func addPitch*(page: var Page; game: Game; lineup: Lineup; targets: Option[PitchTargets]) =
  ## The pitch and the players, who can be dragged if they have targets.
  page.addPicture(pitchPicture, pitchArea.x, pitchArea.y)
  if targets.isSome:
    for place in goalPlace .. lastPlace:
      # In a line that closes up, players are not in the middle of their places.
      let landing = playerArea(place, lineup.chooseWeights(place))
      page.targets.add Target(number: targets.get.place + place, area: placeArea(place, even),
                              isResting: true, landing: some(landing))
  for number in lineup.playing: page.addRun(lineup, number)
  for number in lineup.playing:
    let place = lineup.club.shirts[number].place
    let area = playerArea(place, lineup.chooseWeights(place))
    if targets.isSome:
      page.targets.add Target(number: targets.get.player + number - 1, area: area,
                              isDraggable: true)
    page.addPlayer(game, lineup, number, area)
