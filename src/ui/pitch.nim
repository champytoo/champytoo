## The picture of the pitch, with each player at his place and an arrow to his run.
##
## `formations.nim` explains the places. If the middle of a line is free, the four others share it.

import std/options
import ../sim/games
import ../sim/teams/lineups
import names, page, run_arrow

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
      page.targets.add Target(number: targets.get.place + place, area: placeArea(place, even),
                              isResting: true)
  for number in lineup.playing: page.addRun(lineup, number)
  for number in lineup.playing:
    let place = lineup.club.shirts[number].place
    let area = playerArea(place, lineup.chooseWeights(place))
    if targets.isSome:
      page.targets.add Target(number: targets.get.player + number - 1, area: area,
                              isDraggable: true)
    page.addPlayer(game, lineup, number, area)
