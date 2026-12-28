## The page of a table: a league, or a group of a cup.

import std/[options, strutils]
import ../sim/[games, teams]
import ../sim/competitions/[table_parts, tables]
import bars, page, wording

type
  RecordKind* = enum
    ## Which matches are counted. The points and the order are always those of all.
    overall, atHome, away
  Record = object
    ## What the columns say of a team.
    played: int
    balance: Balance

const
  recordNames: array[RecordKind, string] = ["Overall Record", "Home Record", "Away Record"]
  columnNames = ["P", "W", "D", "L", "F", "A", "Pts"]
  printArea = area(0, 57, 71, 21)
  (listTop, listTopBelowGroup, listBottom) = (80, 120, 421)
  (listLeft, listWidth) = (20, 601)
  listMargin = 2
  rowCount = mostLines + 3 ## with the heads, and one that is shared by the gaps between zones
  weights = [2, 1, 8, 3, 2, 2, 2, 2, 2, 2, 2]
  (placeColumn, fateColumn, nameColumn, nationColumn, playedColumn, pointsColumn) =
    (0, 1, 2, 3, 4, 10)
  recordColumns = 6 .. 8 ## that the name of the record is above of
  gap = 4 ## between two zones
  (lineStart, lineEnd) = (22, 618)
  bottomWeights = [1, 1, 3, 1]
  nationLetters = 3
  (printTarget*, recordTarget*, previousTableTarget*, nextTableTarget*, otherPartTarget*) =
    (0, 1, 2, 3, 4)
  firstPlaceTarget* = 10
  firstClubTarget = 30

func next*(record: RecordKind): RecordKind =
  ## The one that a click leads to.
  if record == high(RecordKind): low(RecordKind) else: succ(record)

func countOnly(line: Standing; kind: RecordKind): Record =
  let balance = case kind
    of overall: line.total
    of atHome: line.home
    of away: line.away
  Record(played: (if kind == overall: line.played else: balance.won + balance.drawn + balance.lost),
         balance: balance)

func nameGroup*(competition: Competition; group: int): string =
  ## Such as `Group A`, or nothing for a league.
  if competition.kind == league: return ""
  let letter = func (number: int): string = $chr(ord('A') + number)
  "Group " & (case competition.groupNames
    of byNumber: $(group + 1)
    of byLetter: letter(group)
    of byLetterAndNumber: letter(group div 2) & $(group mod 2 + 1))

func describe(fate: Fate; kind: CompetitionKind): string =
  ## The letter for what is certain already.
  case fate
  of champion: (if kind == league: "C" else: "Q")
  of goesUp: (if kind == league: "P" else: "Q")
  of goesDown: "R"
  of undecidedYet, inPlayoffs, cannotGoUp: ""

func addHead(page: var Page; columns, rows: seq[Stretch]; record: RecordKind) =
  ## What the columns mean.
  var width = 0
  for column in recordColumns: width += columns[column].size
  let across = Stretch(start: columns[recordColumns.a].start, size: width)
  page.addTarget(recordTarget, area(across, rows[0]))
  page.writeCentered(area(across, rows[0]), [recordNames[record]], style(small, silver))
  for i, name in columnNames:
    page.addButton(area(columns[playedColumn + i], rows[1]), [name], none(int),
                   style(small, black), box(gray))

func addNumbers(page: var Page; columns: seq[Stretch]; row: Stretch; record: Record;
                points: int) =
  let balance = record.balance
  for i, number in [record.played, balance.won, balance.drawn, balance.lost, balance.scored,
                    balance.conceded]:
    page.writeCentered(area(columns[playedColumn + i], row), [align($number, 2)],
                       style(medium, lightCyan))
  page.addButton(area(columns[pointsColumn], row), [align($points, 2)], none(int),
                 style(medium, paleCyan), box(darkBlue))

func addTeam(page: var Page; game: Game; columns: seq[Stretch]; row: Stretch; club: ClubId;
             showsNation: bool; number: int) =
  ## The name of a team, and in European cups where it is from.
  let team = game.clubs[club]
  var name = columns[nameColumn]
  if not showsNation: name.size += columns[nationColumn].size
  page.addTarget(number, area(name, row), club = some(club))
  page.writeLeft(area(name, row), team.englishShortName,
                 style(large, if game.isLedByHuman(club): softYellow else: silver))
  if showsNation:
    let nation = if team.nation.isSome: game.clubs[team.nation.get].englishShortName else: ""
    page.writeCentered(area(columns[nationColumn], row),
                       ["(" & nation[0 ..< min(nationLetters, nation.len)] & ")"],
                       style(small, orange))

func addLines(page: var Page; game: Game; part: TablePart; table: LeagueTable; record: RecordKind;
              columns, rows: seq[Stretch]) =
  ## The teams, with a gap where another zone begins.
  let kind = game.competitions[part.competition].kind
  var offset = rows[1].size div 2
  for i in 0 ..< part.count:
    let number = part.first + i
    let line = table.lines[number]
    if table.hasZoneFrom(number):
      let y = rows[i + 2].start + offset + gap div 2
      page.addLine(lineStart, y, lineEnd, y, cyan, isDashed = true)
      offset += gap
    let row = Stretch(start: rows[i + 2].start + offset, size: rows[i + 2].size)
    page.addButton(area(columns[placeColumn], row), [ordinal(number + 1)],
                   some(firstPlaceTarget + i), style(tiny, cyan), box(darkBlue))
    page.writeCentered(area(columns[fateColumn], row), [line.fate.describe(kind)],
                       style(large, lightCyan))
    page.addTeam(game, columns, row, line.club, showsNation = kind == european,
                 firstClubTarget + i)
    page.addNumbers(columns, row, line.countOnly(record), line.points)

func tablePage*(lettering: Lettering; game: Game; parts: seq[TablePart]; shown: int;
                table: LeagueTable; record: RecordKind): Page =
  ## The part with the number `shown`, of a table that is in `table`.
  let part = parts[shown]
  let competition = game.competitions[part.competition]
  result = newPage(lettering)
  let section = if part.first == 0: "Top" else: "Bottom"
  result.addTitle(competition.name & (if part.isWhole: "" else: " (" & section & ")"),
                  competition.colors)
  let group = competition.nameGroup(part.group)
  if group != "":
    result.addSubtitle(group & (if table.hasBegun: "" else: " Draw"))
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if parts.len > 1: result.addPageCount(shown + 1, parts.len)
  result.addButton(printArea, ["Print"], some(printTarget), style(tiny, white), box(gray))
  let top = if group == "": listTop else: listTopBelowGroup
  let list = area(listLeft, top, listWidth, listBottom - top)
  result.addShade(list)
  let inner = list.inside(listMargin)
  let (columns, rows) = (inner.across.split(weights), inner.down.split(rowCount))
  result.addHead(columns, rows, record)
  result.addLines(game, part, table, record, columns, rows)
  let other = if part.first == 0: "Bottom" else: "Top"
  result.addBar(bottomBar, [barButton(some(previousTableTarget), @["Previous", "Table"], tiny),
                            barButton(some(nextTableTarget), @["Next", "Table"], tiny),
                            doneButton,
                            barButton(some(otherPartTarget), @[other, "Section"], tiny)],
                bottomWeights)
  # The way through all pages, which the page count follows too.
  let isTop = part.first == 0
  result.letTurn(previous = if isTop: previousTableTarget else: otherPartTarget,
                 next = if isTop and not part.isWhole: otherPartTarget else: nextTableTarget)
  result.opening = Opening(screen: "Tables", start: some(firstClubTarget))
