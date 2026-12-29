## The frame of the pages about a match, and what happened in it.

import std/[options, sequtils, strutils, unicode]
import ../sim/[games, teams]
import ../sim/clubs/neighbors
import ../sim/matches/matches
import languages, names, page, page_parts

# --- Report frame ---
# The frame of the pages about a match: the score above, and below it the ways to look at it.

type
  ReportView* = enum
    ## What the page tells. The value is the number of the button that leads to it.
    homePlayersView, incidentsView, statisticsView, ratingsView, awayPlayersView

const
  tacticsTargets*: array[MatchSide, int] = [5, 6]
  reportArea* = area(20, 90, 601, 311)
  reportMargin* = 2

  teamAreas: array[MatchSide, Area] = [area(0, 5, 319, 50), area(321, 5, 319, 50)]
  goalAreas: array[MatchSide, Area] = [area(266, 9, 50, 42), area(586, 9, 50, 42)]
  viewBar = area(10, 414, 621, 31)
  noteHeight = 57 ## where the two notes below the teams are
  leftNote = 5
  rightNote = 635
  duringMatchWeights = [1, 3, 1]

func addTeams*(page: var Page; game: Game; match: Match) =
  ## Both teams in the colors they wear, with their goals.
  for side, team in match.teams:
    let colors = team.colors
    page.addBox(teamAreas[side], box(colors.background))
    page.writeLeft(teamAreas[side], " " & game.clubs[team.club.get].shortName,
                   style(title, colors.text).onBox(colors.background))
    page.addBox(goalAreas[side], box(white))
    page.writeCentered(goalAreas[side], [$team.goals], style(subtitle, black).onBox(white))
  page.addDate(game.weekday, game.today.get)

func describeGround*(game: Game; match: Match): string =
  ## Where a match is, and if both teams are far from home also whose ground it is.
  template venue: untyped = game.clubs[match.venue]
  result = venue.ground
  let kind = game.competitions[match.competition.get].kind
  if kind in {european, international} and
      not game.isAtHome(match.teams[homeSide].club.get, match.venue):
    let country = game.countryOf(match.venue)
    if country.isSome: result.add " (" & game.clubs[country.get].shortName & ")"

func describeTie(match: Match): string =
  ## The goals of both legs, and who is ahead if only those at the other's ground count.
  let (home, away) = (match.teams[homeSide], match.teams[awaySide])
  result = tr("{score} AG", context = "the goals of both legs",
              score = $home.goalsInTie & ":" & $away.goalsInTie)
  if match.isLevel and home.firstLegGoals != away.goals:
    result.add " " & (if away.goals < home.firstLegGoals: tr("(H)", context = "the home side")
                      else: tr("(A)", context = "the away side"))

func describeScore*(match: Match; hasShootout: bool): string =
  ## How the match stood after each of its parts, as far as they are over.
  func isOver(goals: array[MatchSide, int]): bool = goals[homeSide] >= 0
  func describe(goals: array[MatchSide, int]): string = $goals[homeSide] & ":" & $goals[awaySide]
  template goalsOf(part: untyped): array[MatchSide, int] =
    [match.teams[homeSide].score.part, match.teams[awaySide].score.part]
  let (half, full, extra, penalties) = (goalsOf(halfTime), goalsOf(fullTime), goalsOf(extraTime),
                                        goalsOf(shootout))
  result = ""
  if half.isOver: result.add tr("{score} HT", context = "at half time", score = half.describe)
  if full.isOver:
    result.add " " & tr("{score} FT", context = "at full time", score = full.describe)
  if extra.isOver:
    result.add " " & tr("{score} ET", context = "after extra time", score = extra.describe)
  if match.rules.isSecondLeg: result.add " " & match.describeTie
  if hasShootout:
    result.add " "
    if penalties.isOver:
      result.add tr("{score} PN", context = "on penalties", score = penalties.describe)

func addNotes*(page: var Page; left, right: string) =
  ## The two small boxes below the teams.
  if left != "": page.addNote(leftNote, noteHeight, left)
  if right != "": page.addNote(rightNote, noteHeight, right, toLeft = true)

func addViews(page: var Page; game: Game; match: Match; current: ReportView) =
  ## The buttons for the other ways to look at the match.
  template nameOf(side: MatchSide): string = game.clubs[match.teams[side].club.get].shortName
  var buttons: seq[BarButton]
  for view in ReportView:
    let texts = case view
      of homePlayersView: @[homeSide.nameOf, tr"Player Stats"]
      of incidentsView: tr"Match Incidents".inRows
      of statisticsView: tr"Match Stats".inRows
      of ratingsView: tr"Player Ratings".inRows
      of awayPlayersView: @[awaySide.nameOf, tr"Player Stats"]
    buttons.add barButton(some(ord(view)), texts, tiny,
                          if view == current: softYellow else: silver,
                          if view == current: darkGray else: gray)
  page.addBar(viewBar, buttons)

func isRunning*(game: Game; match: Match): bool =
  ## Is the match going on right now?
  game.clubs[match.teams[homeSide].club.get].matchPhase == duringMatch

func addExit(page: var Page; game: Game; match: Match) =
  ## The button to leave the page, and during a match those to change the teams.
  if not game.isRunning(match):
    page.addDone
    return
  template tacticsButton(side: MatchSide): BarButton =
    barButton(some(tacticsTargets[side]),
              @[game.clubs[match.teams[side].club.get].shortName, tr"Tactics"], tiny)
  page.addBar(bottomBar, [tacticsButton(homeSide), doneButton, tacticsButton(awaySide)],
              duringMatchWeights)

func addButtons*(page: var Page; game: Game; match: Match; view: ReportView) =
  ## All below what the page tells.
  page.addViews(game, match, view)
  page.addExit(game, match)

func reportFrame*(lettering: Lettering; game: Game; report: MatchReport; title: string): Page =
  ## The page of a report down to where it tells something.
  template match: untyped = report.match
  result = newPage(lettering)
  result.addTeams(game, match)
  let place = tr("{occasion} From {ground}", occasion = report.occasion,
                 ground = game.describeGround(match))
  result.addNotes(place & (if title != "": "- " & title else: ""),
                  match.describeScore(hasShootout = match.teams[homeSide].score.shootout >= 0))
  result.addShade(reportArea)

# --- Match incidents ---
# What happened in a match: the goals, and below them other things of note.

type
  Row = object
    ## A line about somebody.
    side: MatchSide ## where it stands
    wearer: Option[tuple[side: MatchSide; shirt: int]] ## none in a line that only goes on
    kind: IncidentKind ## what he did
    minutes: string
    color: PaletteColor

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
  case incident.kind
  of penaltyGoal: tr("pen {minute}", context = "a goal from a penalty", minute = incident.minute)
  of goalByOpponent: tr("og {minute}", context = "an own goal", minute = incident.minute)
  else: $incident.minute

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
    var row = Row(side: side, wearer: some((goal.scorerSide, goal.shirt)), kind: goal.kind,
                  color: silver, minutes: goal.describeGoal)
    for other in goals[i + 1 .. ^1]:
      if not goal.isAlike(other): continue
      let minute = if other.kind == penaltyGoal: other.describeGoal else: $other.minute
      row.minutes.add separator
      if row.minutes.runeLen + minute.runeLen > mostMinuteLetters:
        result.add row
        row = Row(side: side, color: silver)
      row.minutes.add minute
    result.add row

func listOthers(match: Match; side: MatchSide; kind: IncidentKind; color: PaletteColor): seq[Row] =
  ## All of another kind in the order they happened.
  result = @[]
  for incident in match.incidents:
    if incident.side == side and incident.kind == kind:
      result.add Row(side: side, wearer: some((side, incident.shirt)), kind: kind,
                     minutes: $incident.minute, color: color)

func listIncidents(match: Match; side: MatchSide): seq[Row] =
  match.listGoals(side) &
    match.listOthers(side, penaltyMissed, lightCyan) &
    match.listOthers(side, dismissal, softRed) &
    match.listOthers(side, injury, green)

func listShootout(match: Match; side: MatchSide): seq[Row] =
  ## Who took the penalties of a shootout. Those who missed are pale.
  result = @[]
  for incident in match.incidents:
    if incident.side == side and incident.kind in shootoutKinds:
      result.add Row(side: side, wearer: some((side, incident.shirt)), kind: incident.kind,
                     color: if incident.kind == shootoutGoal: silver else: lightGray)

func describe(kind: IncidentKind; name: string): string =
  ## Who it was, and what he did if that is not a goal in the match.
  case kind
  of goal, penaltyGoal, goalByOpponent: name
  of penaltyMissed: tr("{name} missed pen", name = name)
  of shootoutGoal: tr("{name} scored", name = name)
  of shootoutMiss: tr("{name} missed", name = name)
  of dismissal: tr("{name} sent off", name = name)
  of injury: tr("{name} injured", name = name)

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
    page.writeLeft(at(first), row.kind.describe(report.nameWearer(side, shirt)),
                   style(large, row.color))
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
      page.writeLeft(areaOf(title), tr"Penalty shoot-out :", style(large, orange))
    for side in MatchSide:
      used[side] = title + 1
      for row in match.listShootout(side):
        page.write(report, row, used[side], columns)
        inc used[side]
  let isTooEarly = game.isRunning(match) and match.period == firstHalf
  if match.attendance != 0 and not isTooEarly and used[homeSide] < rowCount:
    page.writeLeft(areaOf(used[homeSide]),
                   tr("Attendance {number}", number = insertSep($match.attendance, ',')),
                   style(large, cyan))
