## What happened in a match: the goals, and below them other things of note.

import std/[options, sequtils, strutils]
import ../sim/games
import ../sim/matches/matches
import names, page, report_frame

type
  Row = object
    ## A line about somebody.
    side: MatchSide ## where it stands
    wearer: Option[tuple[side: MatchSide, shirt: int]] ## none in a line that only goes on
    text: string ## behind his name
    minutes: string
    color: PaletteColor
  Words = tuple[text: string, color: PaletteColor]

const
  playerTargets: array[MatchSide, int] = [10, 30]
  columnWeights = [10, 4, 1, 10, 4]
  nameColumns: array[MatchSide, int] = [0, 3]
  rowCount = 14
  goalKinds = {goal, penaltyGoal, goalByOpponent}
  shootoutKinds = {shootoutGoal, shootoutMiss}
  mostMinuteLetters = 9 ## in one line
  separator = ", "

func scorerSide(incident: Incident): MatchSide =
  ## The team of the man who shot. An own goal counts for the other one.
  if incident.kind == goalByOpponent: incident.side.other else: incident.side

func describeGoal(incident: Incident): string =
  let mark = case incident.kind
    of penaltyGoal: "pen "
    of goalByOpponent: "og "
    else: ""
  mark & $incident.minute

func isAlike(goal, other: Incident): bool =
  ## Do both belong to the same line? Own goals have their own.
  other.kind in goalKinds and other.side == goal.side and other.shirt == goal.shirt and
    (other.kind == goalByOpponent) == (goal.kind == goalByOpponent)

func listGoals(match: Match; side: MatchSide): seq[Row] =
  ## The goals that count for a side, those of each player together.
  let goals = match.incidents.filterIt(it.side == side and it.kind in goalKinds)
  result = @[]
  for i, goal in goals:
    if goals[0 ..< i].anyIt(goal.isAlike(it)): continue
    var row = Row(side: side, wearer: some((goal.scorerSide, goal.shirt)), color: silver,
                  minutes: goal.describeGoal)
    for other in goals[i + 1 .. ^1]:
      if not goal.isAlike(other): continue
      let minute = (if other.kind == penaltyGoal: "pen " else: "") & $other.minute
      row.minutes.add separator
      if row.minutes.len + minute.len > mostMinuteLetters:
        result.add row
        row = Row(side: side, color: silver)
      row.minutes.add minute
    result.add row

func listOthers(match: Match; side: MatchSide; kind: IncidentKind; words: Words): seq[Row] =
  ## All of another kind in the order they happened.
  result = @[]
  for incident in match.incidents:
    if incident.side == side and incident.kind == kind:
      result.add Row(side: side, wearer: some((side, incident.shirt)), text: words.text,
                     minutes: $incident.minute, color: words.color)

func listIncidents(match: Match; side: MatchSide): seq[Row] =
  match.listGoals(side) &
    match.listOthers(side, penaltyMissed, (" missed pen", lightCyan)) &
    match.listOthers(side, dismissal, (" sent off", softRed)) &
    match.listOthers(side, injury, (" injured", green))

func listShootout(match: Match; side: MatchSide): seq[Row] =
  ## Who took the penalties of a shootout. Those who missed are pale.
  result = @[]
  for incident in match.incidents:
    if incident.side == side and incident.kind in shootoutKinds:
      let hasScored = incident.kind == shootoutGoal
      result.add Row(side: side, wearer: some((side, incident.shirt)),
                     text: if hasScored: " scored" else: " missed",
                     color: if hasScored: silver else: lightGray)

func write(page: var Page; report: MatchReport; row: Row; number: int; columns: seq[Area]) =
  ## Write a line, counted from 0, whose name leads to the player.
  if number >= rowCount: return
  let down = reportArea.inside(reportMargin).down.split(rowCount)[number]
  let first = nameColumns[row.side]
  func at(column: int): Area = area(columns[column].across, down)
  if row.wearer.isSome:
    let (side, shirt) = row.wearer.get
    let person = report.names[side][shirt]
    if person.player.isSome:
      page.addTarget(playerTargets[row.side] + number, at(first), player = person.player)
    page.writeLeft(at(first), report.nameWearer(side, shirt) & row.text, style(large, row.color))
  page.writeLeft(at(first + 1), row.minutes, style(large, softYellow))

func addIncidents*(page: var Page; game: Game; report: MatchReport) =
  ## Everything that the page tells.
  let columns = reportArea.inside(reportMargin).columns(columnWeights)
  let rows = reportArea.inside(reportMargin).rows(rowCount)
  template match: untyped = report.match
  func areaOf(number: int): Area = area(columns[0].across, rows[number].down)
  var used: array[MatchSide, int]
  for side in MatchSide:
    for row in match.listIncidents(side):
      page.write(report, row, used[side], columns)
      inc used[side]
  if match.incidents.anyIt(it.kind in shootoutKinds):
    let title = max(used[homeSide], used[awaySide])
    if title < rowCount:
      page.writeLeft(areaOf(title), "Penalty shoot-out :", style(large, orange))
    for side in MatchSide:
      used[side] = title + 1
      for row in match.listShootout(side):
        page.write(report, row, used[side], columns)
        inc used[side]
  let isTooEarly = game.isRunning(match) and match.period == firstHalf
  if match.attendance != 0 and not isTooEarly and used[homeSide] < rowCount:
    page.writeLeft(areaOf(used[homeSide]), "Attendance " & insertSep($match.attendance, ','),
                   style(large, cyan))
