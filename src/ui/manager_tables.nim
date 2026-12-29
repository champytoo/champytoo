## The tables of managers: the best known, those with most points, and those who may lose their job.

import std/options
import ../sim/games
import ../sim/managers/manager_tables
import bars, display, languages, main_menu, names, page, wording

const
  tableNames: array[ManagerTableKind, Text] = [
    english"Overall Reputations", english"Performance Points", english"Job News"]
  tableTitle = english"Manager Table"
  rowsPerPage* = 12
  listArea = area(20, 120, 601, 301)
  listMargin = 2
  weights = [2, 10, 7, 3]
  firstManagerTarget = 10
  firstClubTarget = firstManagerTarget + rowsPerPage
  (previousTarget*, nextTarget*) = (0, 1)

func describeReputation(reputation: int): string =
  if reputation >= 175: tr("Superb", context = "the reputation of a manager")
  elif reputation >= 150: tr("Very Good", context = "the reputation of a manager")
  elif reputation >= 125: tr("Good", context = "the reputation of a manager")
  elif reputation >= 75: tr("Ok", context = "the reputation of a manager")
  elif reputation >= 0: tr("None", context = "the reputation of a manager")
  else: ""

func describe(kind: ManagerTableKind; row: TableRow): string =
  ## What the last column says.
  case kind
  of byReputation: describeReputation(row.value)
  of byPoints: $row.value
  of byDanger:
    if row.manager.isNone: tr("Available", context = "the job of a manager")
    elif row.value > 0: tr("V.Insecure", context = "the job of a manager")
    else: tr("Insecure", context = "the job of a manager")

func describeClub(game: Game; row: TableRow): string =
  ## Where a manager is, which can be two teams.
  template name(team: Option[ClubId]): string =
    if team.isSome: game.clubs[team.get].englishShortName else: ""
  if row.club.isNone and row.nationalTeam.isNone: return tr"No Club"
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
                                    else: tr"No Manager"), style(large, color))
  let club = if row.club.isSome: row.club else: row.nationalTeam
  if club.isSome: page.addTarget(firstClubTarget + line, columns[2], club = club)
  page.writeLeft(columns[2], " " & game.describeClub(row), style(medium, lightCyan))
  page.addButton(columns[3], [kind.describe(row)], none(int),
                 style(if kind == byPoints: small else: tiny, black), box(gray))

func managerTablePage*(lettering: Lettering; game: Game; kind: ManagerTableKind;
                       rows: seq[TableRow]; shown, count: int; writesWrongPlaces = false): Page =
  ## One of the `count` pages of a table.
  result = newPage(lettering, managersPhoto)
  result.addTitle(tableTitle.tr)
  result.addSubtitle(tableNames[kind].tr)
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
  Message(heading: tableTitle.tr, title: tableNames[kind].tr, text: tr"No table to view",
          isLine: true)
