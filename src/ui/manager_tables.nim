## The tables of managers: the best known, those with most points, and those who may lose their job.

import std/options
import ../sim/games
import ../sim/managers/manager_tables
import bars, display, main_menu, names, page, wording

const
  tableNames: array[ManagerTableKind, string] = [
    "Overall Reputations", "Performance Points", "Job News"]
  tableTitle = "Manager Table"
  rowsPerPage* = 12
  listArea = area(20, 120, 601, 301)
  listMargin = 2
  weights = [2, 10, 7, 3]
  firstManagerTarget = 10
  firstClubTarget = firstManagerTarget + rowsPerPage
  (previousTarget*, nextTarget*) = (0, 1)

  # How good a reputation is called, from which number on.
  reputations = [(175, "Superb"), (150, "Very Good"), (125, "Good"), (75, "Ok"), (0, "None")]

func describeReputation(reputation: int): string =
  for (least, name) in reputations:
    if reputation >= least: return name
  ""

func describe(kind: ManagerTableKind; row: TableRow): string =
  ## What the last column says.
  case kind
  of byReputation: describeReputation(row.value)
  of byPoints: $row.value
  of byDanger:
    if row.manager.isNone: "Available" elif row.value > 0: "V.Insecure" else: "Insecure"

func describeClub(game: Game; row: TableRow): string =
  ## Where a manager is, which can be two teams.
  template name(team: Option[ClubId]): string =
    if team.isSome: game.clubs[team.get].englishShortName else: ""
  if row.club.isNone and row.nationalTeam.isNone: return "No Club"
  let separator = if row.club.isSome and row.nationalTeam.isSome: "/" else: ""
  row.club.name & separator & row.nationalTeam.name

func addRow(page: var Page; game: Game; kind: ManagerTableKind; row: TableRow; place: string;
            line: int; columns: seq[Area]) =
  ## One manager or job.
  page.addButton(columns[0], [place], none(int), style(small, cyan), box(darkBlue))
  let manager = row.manager
  if manager.isSome:
    page.targets.add Target(number: firstManagerTarget + line, area: columns[1], manager: manager)
  let color = if manager.isNone: gold
              elif game.managers[manager.get].human.isSome: softYellow
              else: silver
  page.writeLeft(columns[1], " " & (if manager.isSome: game.managers[manager.get].fullName
                                    else: "No Manager"), style(large, color))
  let club = if row.club.isSome: row.club else: row.nationalTeam
  if club.isSome: page.addTarget(firstClubTarget + line, columns[2], club = club)
  page.writeLeft(columns[2], " " & game.describeClub(row), style(medium, lightCyan))
  page.addButton(columns[3], [kind.describe(row)], none(int),
                 style(if kind == byPoints: small else: tiny, black), box(gray))

func managerTablePage*(lettering: Lettering; game: Game; kind: ManagerTableKind;
                       rows: seq[TableRow]; shown, count: int; writesWrongPlaces = false): Page =
  ## One of the `count` pages of a table.
  result = newPage(lettering, managersPhoto)
  result.addTitle(tableTitle)
  result.addSubtitle(tableNames[kind])
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if count > 1: result.addPageCount(shown, count)
  result.addShade(listArea)
  let inner = listArea.inside(listMargin)
  let down = inner.down.split(rowsPerPage + 1)
  let across = inner.across.split(weights)
  let first = (shown - 1) * rowsPerPage
  for line in 0 ..< min(rowsPerPage, rows.len - first):
    let row = Stretch(start: down[line].start + down[0].size div 2, size: down[line].size)
    var columns: seq[Area]
    for part in across: columns.add area(part, row)
    let place = (first + line + 1).ordinal(isWrongFrom111 = writesWrongPlaces)
    result.addRow(game, kind, rows[first + line], place, line, columns)
  result.addBottom(previousTarget, nextTarget)

func emptyTable*(kind: ManagerTableKind): Message =
  Message(heading: tableTitle, title: tableNames[kind], text: "No table to view", isLine: true)
