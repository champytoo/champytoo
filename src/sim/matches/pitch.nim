## The pitch as a match sees it: where the ball is, who is likely to be there, and how far it is
## from one place to another.
##
## The side with the ball sees 24 zones in six rows of four, from its own goal on, each row from the
## left. The last row is the opponent's penalty area, with the goal behind its two zones in the
## middle. Zone 0 is the own goal itself. The players' places are those of `formations.nim`.

import std/math
import ../teams/formations

type
  Zone* = range[0 .. 24]
  Third* = enum
    ## A part of the pitch, for the side with the ball.
    ownThird, middleThird, lastThird

const
  ownGoal* = Zone(0)
  centerSpot* = Zone(10)
  rowLength* = 4
  rowCount = 6
  lastRow* = rowCount - 1
  lastZone = high(Zone)
  penaltyArea = Zone(21) .. lastZone
  inFrontOfGoal* = {Zone(22), Zone(23)}
  shootingZones* = {Zone(18), Zone(19)} + inFrontOfGoal
  oneZone = 100 ## the distance to the next one

  # How often the players of a line are in each row, and those of a column on each side.
  rowShares: array[rowCount, array[rowCount, int]] = [
    [50, 25, 15, 10, 0, 0], [40, 40, 9, 9, 1, 1], [20, 28, 28, 19, 4, 1],
    [10, 15, 20, 20, 20, 15], [0, 1, 10, 29, 40, 20], [0, 0, 1, 14, 20, 65]]
  columnShares: array[lineWidth, array[rowLength, int]] = [
    [60, 25, 10, 5], [20, 45, 25, 10], [13, 37, 37, 13], [10, 25, 45, 20], [5, 10, 25, 60]]
  # The own goal is between two zones, so this is the mean of both. The original looks beside that
  # list for the left column, and in the column before for the others.
  ownGoalShares: array[lineWidth, int] = [17, 35, 37, 35, 17]
  leaningShares: array[lineWidth, int] = [65, 5, 10, 13, 20]
  goalkeeperInGoal = 6000
  goalkeeperInFront = 2000
  forwardEase = 12 ## how much nearer a zone further back is than one further on

func row*(zone: Zone): int = (max(1, zone) - 1) div rowLength
  ## The row of a zone, from 0 at the own goal.

func column*(zone: Zone): int = (if zone == ownGoal: 1 else: (zone - 1) mod rowLength)
  ## Where a zone is in its row, from 0 at the left.

func zoneAt*(row, column: int): Zone = Zone(row * rowLength + column + 1)

func isCentral*(zone: Zone): bool = zone.column in 1 .. 2
  ## Is it one of the two in the middle of its row?

func seenByOpponent*(zone: Zone): Zone =
  ## The same place for the other side. The own goal is for them the zone in front of it.
  if zone == ownGoal: Zone(23) else: Zone(lastZone + 1 - zone)

func third*(zone: Zone): Third =
  case zone
  of 0 .. 8: ownThird
  of 9 .. 16: middleThird
  of 17 .. 24: lastThird

func findPresence(place: Place; zone: Zone; leansLeft: bool): int =
  if place == goalPlace:
    case zone
    of ownGoal: goalkeeperInGoal
    of 2, 3: goalkeeperInFront
    else: 0
  else:
    let column = place.columnOf
    rowShares[place.lineOf - 1][zone.row] *
      (if zone != ownGoal: columnShares[column][zone.column]
       elif leansLeft: leaningShares[column]
       else: ownGoalShares[column])

func findDistance(start, target: Zone): int =
  let rows = start.row - target.row
  let straight = max(oneZone, int(oneZone * sqrt(float((start.column - target.column) ^ 2 +
      rows ^ 2))))
  if start in penaltyArea and target in penaltyArea: oneZone
  elif rows > -1: straight div forwardEase
  else: straight

func findRunLength(place, run: Place; leansLeft: bool): int =
  ## How long a run is, by how much more or less often it takes somebody to each corner beside the
  ## own goal. The original forgets the right one, so that runs at the left seem to be longer. The
  ## goalkeeper counts as if he had the third place of the first line.
  func measure(corner: int): float =
    func shares(place: Place): (int, int) =
      let counted = if place == goalPlace: Place(3) else: place
      (rowShares[counted.lineOf - 1][0], columnShares[counted.columnOf][corner])
    let ((rowShare, columnShare), (otherRowShare, otherColumnShare)) = (shares(place), shares(run))
    sqrt(float((rowShare - otherRowShare) ^ 2 + (columnShare - otherColumnShare) ^ 2))
  let left = measure(0)
  int(if leansLeft: left else: (left + measure(rowLength - 1)) / 2)

func listPresences(leansLeft: bool): array[Place, array[Zone, int16]] =
  result = default(array[Place, array[Zone, int16]])
  for place, presences in result.mpairs:
    for zone, presence in presences.mpairs: presence = int16(findPresence(place, zone, leansLeft))

func listDistances(): array[Zone, array[Zone, int16]] =
  result = default(array[Zone, array[Zone, int16]])
  for start, distances in result.mpairs:
    for target, distance in distances.mpairs: distance = int16(findDistance(start, target))

func listRunLengths(leansLeft: bool): array[Place, array[Place, int16]] =
  result = default(array[Place, array[Place, int16]])
  for place, lengths in result.mpairs:
    for run, length in lengths.mpairs: length = int16(findRunLength(place, run, leansLeft))

const
  presences = [false: listPresences(false), true: listPresences(true)]
  distances = listDistances()
  runLengths = [false: listRunLengths(false), true: listRunLengths(true)]

func presence*(place: Place; zone: Zone; leansLeft: bool): int = presences[leansLeft][place][zone]
  ## How likely the man of a place is in a zone, up to 6000. If it `leansLeft`, the men at the left
  ## are mostly at the own goal, as in the original.

func distance*(start, target: Zone): int = distances[start][target]
  ## How hard it is to get the ball from a zone to another: 100 or more on the way forward.

func runLength*(place, run: Place; leansLeft: bool): int = runLengths[leansLeft][place][run]
  ## How tiring it is to run from a place to another. If it `leansLeft`, runs at the left are more
  ## tiring than those at the right, as in the original.
