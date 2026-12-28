## The players of a match in lists: how good all of them were, or in numbers what those of one team
## did.

import std/options
import ../sim/matches/matches
import ../sim/teams/lineups
import appearances, names, page, player_counts, report_frame

type
  Column = enum
    ## The parts of a row about one player in the list of both teams.
    shirtColumn, cardsColumn, nameColumn, statusColumn, ratingColumn, goalsColumn
  Row = array[Column, Area]

const
  ratingsTargets: array[MatchSide, int] = [10, 30]
  countTargets* = 50 .. 65 ## the headings, which explain themselves
  rowCount = 17 ## of the ratings half of one is free above the list, and half below
  ratingsWeights = [3, 1, 15, 4, 3, 1, 5, 3, 1, 15, 4, 3, 1]
  firstColumns: array[MatchSide, int] = [0, 7]
  countsWeights = [3, 1, 12, 4, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]
  firstCount = 4 ## its column
  darkHeadings = {tacklesTried .. tacklesAgainstChance, opponentsPassed .. goalsScored}
  darkNumbers = {tacklesTried .. tacklesAgainstChance, opponentsPassed, assistsGiven}

func addShirt(page: var Page; number: int; area: Area) =
  page.addButton(area, [$number], none(int), style(small, cyan),
                 box(if number <= lineupSize: blue else: darkBlue))

func addName(page: var Page; report: MatchReport; side: MatchSide; number: int; name: string;
             row: Row; target: int) =
  ## A name that leads to the player, as wide as there is nothing behind it.
  template team: untyped = report.match.teams[side]
  let appearance = team.appearances[number]
  var area = row[nameColumn]
  if appearance.minuteOn == 0 and appearance.minuteOff == 0: area.width += row[statusColumn].width
  let isBest = report.match.bestTeam == team.club and report.match.bestShirt == number
  let color = if isBest: lightCyan elif appearance.rating == 0: paleGray else: silver
  let player = report.names[side][number].player
  if player.isSome: page.addTarget(target, area, player = player)
  page.writeLeft(area, " " & name & (if team.shownCaptain == number: " (c)" else: ""),
                 style(small, color))

iterator listShirts(match: Match; side: MatchSide; lastShirt: int): int =
  ## The numbers that somebody has.
  for number in 1 .. lastShirt:
    if match.teams[side].appearances[number].wearer.isSome: yield number

func rowOf(columns: openArray[Area]; down: Stretch): Row =
  result = default(Row)
  for column, area in result.mpairs:
    if ord(column) < columns.len: area = area(columns[ord(column)].across, down)

func addRatings*(page: var Page; report: MatchReport; lastShirt: int) =
  ## Both teams, with how good each player was, up to the last number on a shirt.
  let columns = reportArea.inside(reportMargin).columns(ratingsWeights)
  let rows = reportArea.inside(reportMargin).down.split(rowCount)
  for side, team in report.match.teams:
    let first = firstColumns[side]
    for number in report.match.listShirts(side, lastShirt):
      let down = Stretch(start: rows[number - 1].start + rows[0].size div 2,
                         size: rows[number - 1].size)
      let row = columns[first .. first + ord(high(Column))].rowOf(down)
      let appearance = team.appearances[number]
      page.addShirt(number, row[shirtColumn])
      page.addCards(appearance, row[cardsColumn])
      page.addName(report, side, number, report.names[side][number].fullName, row,
                   ratingsTargets[side] + number - 1)
      page.addStatus(appearance, row[statusColumn])
      if appearance.rating > 0:
        page.writeCentered(row[ratingColumn], [$appearance.rating], style(small, lightCyan))
      if appearance.goals > 0:
        page.writeCentered(row[goalsColumn], [$appearance.goals], style(tiny, softYellow))

func colorOf(count: Count; number: int): PaletteColor =
  case count
  of goalsScored: (if number == 0: darkCyan else: softYellow)
  of conditionNow: gold
  of overallRating: cyan
  else: (if count in darkNumbers: darkCyan else: cyan)

func addCounts*(page: var Page; report: MatchReport; side: MatchSide; lastShirt: int) =
  ## What each player of a team did.
  let columns = reportArea.inside(reportMargin).columns(countsWeights)
  let rows = reportArea.inside(reportMargin).down.split(rowCount)
  for count, heading in headings:
    let area = area(columns[firstCount + ord(count)].across, rows[0])
    page.addButton(area, [heading], some(countTargets.a + ord(count)), style(tiny, silver),
                   box(if count in darkHeadings: darkGray else: gray))
    page.targets[^1].isHint = true
  for number in report.match.listShirts(side, lastShirt):
    let appearance = report.match.teams[side].appearances[number]
    let row = columns[0 ..< firstCount].rowOf(rows[number])
    page.addShirt(number, row[shirtColumn])
    page.addCards(appearance, row[cardsColumn])
    page.addName(report, side, number, report.nameWearer(side, number), row,
                 ratingsTargets[homeSide] + number - 1)
    page.addStatus(appearance, row[statusColumn])
    if appearance.rating == 0: continue
    for count in Count:
      let area = area(columns[firstCount + ord(count)].across, rows[number])
      let value = appearance.count(count)
      if count == overallRating: page.addBox(area, box(darkBlue))
      let style = style(small, count.colorOf(value))
      page.writeCentered(area, [$value], if count == overallRating: style.onBox(darkBlue)
                                         else: style)
