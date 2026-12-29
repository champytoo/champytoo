## The tables of a competition: of its teams, their form and crowds, and its best players.

import std/[options, strutils]
import ../sim/[clubs, games, teams]
import ../sim/competitions/[standings, tables]
import display, languages, list_pages, names, page, page_parts, wording

# --- Competition table ---
# The page of a table: a league, or a group of a cup.

type
  RecordKind* = enum
    ## Which matches are counted. The points and the order are always those of all.
    overall, atHome, away
  Record = object
    ## What the columns say of a team.
    played: int
    balance: Balance

const
  recordNames: array[RecordKind, Text] = [
    english"Overall Record", english"Home Record", english"Away Record"]
  printArea = area(0, 57, 71, 21)
  (listTop, listTopBelowGroup, listBottom) = (80, 120, 421)
  (listLeft, listWidth) = (20, 601)
  listMargin = 2
  rowCount = mostLines + 3 ## with the heads, and one that is shared by the gaps between zones
  tableWeights = [2, 1, 8, 3, 2, 2, 2, 2, 2, 2, 2]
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

func columnNames(): array[7, string] =
  [tr("P", context = "the head of a column in a league table"),
   tr("W", context = "the head of a column in a league table"),
   tr("D", context = "the head of a column in a league table"),
   tr("L", context = "the head of a column in a league table"),
   tr("F", context = "the head of a column in a league table"),
   tr("A", context = "the head of a column in a league table"),
   tr("Pts", context = "the head of a column in a league table")]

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
  page.writeCentered(area(across, rows[0]), [recordNames[record].tr], style(small, silver))
  for i, name in columnNames():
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
  let isTop = part.first == 0
  result.addTitle((if part.isWhole: competition.name
                   elif isTop: tr("{competition} (Top)", competition = competition.name)
                   else: tr("{competition} (Bottom)", competition = competition.name)),
                  competition.colors)
  let isGroup = competition.kind != league
  if isGroup:
    let name = competition.groupNames.nameGroup(part.group)
    result.addSubtitle(if table.hasBegun: tr("Group {group}", group = name)
                       else: tr("Group {group} Draw", group = name))
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if parts.len > 1: result.addPageCount(shown + 1, parts.len)
  result.addButton(printArea, [tr"Print"], some(printTarget), style(tiny, white), box(gray))
  let top = if isGroup: listTopBelowGroup else: listTop
  let list = area(listLeft, top, listWidth, listBottom - top)
  result.addShade(list)
  let inner = list.inside(listMargin)
  let (columns, rows) = (inner.across.split(tableWeights), inner.down.split(rowCount))
  result.addHead(columns, rows, record)
  result.addLines(game, part, table, record, columns, rows)
  let other = if isTop: tr"Bottom Section" else: tr"Top Section"
  result.addBar(bottomBar, [barButton(some(previousTableTarget), tr"Previous Table".inRows, tiny),
                            barButton(some(nextTableTarget), tr"Next Table".inRows, tiny),
                            doneButton,
                            barButton(some(otherPartTarget), other.inRows, tiny)],
                bottomWeights)
  # The way through all pages, which the page count follows too.
  result.letTurn(previous = if isTop: previousTableTarget else: otherPartTarget,
                 next = if isTop and not part.isWhole: otherPartTarget else: nextTableTarget)
  result.opening = Opening(screen: "Tables", start: some(firstClubTarget))

# --- Club tables ---
# The tables of clubs: how they have played lately, and how many come to see them.

const
  clubTitles: array[ClubTableKind, Text] = [english"Team Form", english"Average Attendance"]
  # Behind the name there is an empty column.
  clubWeights: array[ClubTableKind, seq[int]] = [@[2, 10, 4, 3, 3], @[2, 10, 7, 3]]
  firstListedClubTarget = 2
  formPitch = 11 ## so that the results of all clubs are below each other
  resultLetters = [(winForm, "W"), (scoreDrawForm, "X"), (goallessForm, "D"), (lossForm, "L")]

func describe(form: Form): string =
  ## A letter for each of the last matches, the oldest first.
  for i in countdown(form.high, 0):
    for (value, letter) in resultLetters:
      if form[i] == value: result.add letter
  result = result.alignLeft(form.len)

func addRow(page: var Page; game: Game; kind: ClubTableKind; row: ClubTableRow; place: string;
            line: int) =
  ## One club.
  let cells = clubWeights[kind].cells(line)
  let club = game.clubs[row.club]
  page.addNumber(cells[0], place)
  page.addTarget(firstListedClubTarget + line, cells[1], club = some(row.club))
  page.writeLeft(cells[1], " " & club.englishLongName,
                 style(large, if game.isLedByHuman(row.club): softYellow else: silver))
  case kind
  of byForm:
    for i, form in [club.homeForm, club.awayForm]:
      page.addButton(cells[3 + i], [form.describe], none(int),
                     style(tiny, black).spaced(formPitch), box(gray))
  of byCrowds: page.addValue(cells[3], insertSep($row.value, ','))

func clubTablePage*(lettering: Lettering; game: Game; competition: CompetitionId;
                    kind: ClubTableKind; rows: seq[ClubTableRow]; pages: Pages;
                    writesWrongPlaces = false): Page =
  ## One of the pages of a table.
  result = listPage(lettering, game, competition, clubTitles[kind].tr, pages)
  let shown = pages.rowsShown(rows.len)
  for i in shown:
    let place = (i + 1).ordinal(isWrongFrom111 = writesWrongPlaces)
    result.addRow(game, kind, rows[i], place, i - shown.a)

func emptyClubTable*(competition: CompetitionId): Message =
  Message(competition: some(competition), text: tr"No table to view", isLine: true)

# --- Progress ---
# The page of a team's way through a league: its place in the table after each match.

type Scale = object
  ## Where the numbers from 1 to `count` are on the page.
  start, step, count: int

const
  graphArea = area(20, 110, 601, 311)
  graphMargin = 27 ## for the numbers beside it
  halfwayFrom = 10 ## a longer scale has a number in the middle too
  labelDistance = 4
  labelRise = 4 ## of a number beside its line

func scaleFor(stretch: Stretch; count: int): Scale =
  ## As large as whole pixels for each step allow, in the middle.
  let step = (stretch.size - 1 - graphMargin) div (count - 1)
  let unused = stretch.size - step * (count - 1)
  Scale(start: stretch.start + unused div 2, step: step, count: count)

func at(scale: Scale; number: int): int = scale.start + (number - 1) * scale.step

func ending(scale: Scale): int = scale.at(scale.count)

func labels(scale: Scale): seq[int] =
  ## Which numbers are written.
  result.add 1
  if scale.count >= halfwayFrom: result.add (scale.count + 1) div 2
  result.add scale.count

func addGrid(page: var Page; matches, places: Scale) =
  for match in 1 .. matches.count:
    page.addLine(matches.at(match), places.start, matches.at(match), places.ending, darkBlue)
  for place in 1 .. places.count:
    page.addLine(matches.start, places.at(place), matches.ending, places.at(place), darkBlue)

func addLabels(page: var Page; matches, places: Scale) =
  let look = Style(size: tiny, color: silver)
  for place in places.labels:
    let width = page.lettering.width($place, tiny)
    page.writeAt(matches.start - width - labelDistance, places.at(place) - labelRise, $place, look)
  for match in matches.labels:
    let width = page.lettering.width($match, tiny)
    page.writeAt(matches.at(match) - width div 2, places.ending + labelDistance, $match, look)

func addProgress(page: var Page; matches, places: Scale; line: Standing) =
  ## The line from place to place. Matches that are still to come have none.
  var last = none((int, int))
  for match in 1 .. matches.count:
    if line.positions[match] == 0: continue
    let point = (matches.at(match), places.at(line.positions[match]))
    let start = last.get(point)
    page.addLine(start[0], start[1], point[0], point[1], lightCyan)
    last = some(point)

func progressPage*(lettering: Lettering; game: Game; competition: CompetitionId;
                   table: LeagueTable; line: Standing): Page =
  let club = game.clubs[line.club]
  result = newPage(lettering, anyPhoto)
  result.addTitle(club.englishLongName, club.homeColors)
  result.addSubtitle(tr("{competition} Progress",
                        competition = game.competitions[competition].name))
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  let matches = graphArea.across.scaleFor(table.matches)
  let places = graphArea.down.scaleFor(table.lines.len)
  result.addShade(graphArea)
  result.addGrid(matches, places)
  result.addLabels(matches, places)
  result.addProgress(matches, places, line)
  result.addDone

# --- Best players ---
# The best players of a competition.

const
  columns = [2, 10, 8, 2]
  (firstPlayerTarget, firstPlayersClubTarget) = (2, 3) ## those of the next row are two higher
  buttons: array[PlayerTable, Text] = [
    english"Top Average Ratings", english"Top Goalscorers", english"Most Goal Assists",
    english"Most M-O-M Awards", english"Worst Discipline"]
  playerTitles: array[PlayerTable, Text] = [
    english"Top Average Ratings", english"Top Goalscorers", english"Most Goal Assists",
    english"Most Man Of Match Awards", english"Worst Discipline"]

func describeKind(game: Game; id: CompetitionId): string =
  ## All international competitions share their tables, and so do the European ones.
  case game.competitions[id].kind
  of international: tr"International Matches"
  of european: tr"European Competition"
  of league, domesticCup: game.competitions[id].name

func playerTablesMenu*(lettering: Lettering; game: Game; competition: CompetitionId): Page =
  ## Where the player chooses one of the tables.
  var menu = Menu(title: game.describeKind(competition),
                  colors: game.competitions[competition].colors, subtitle: tr"Player Tables")
  for table, text in buttons: menu.items.add MenuItem(text: text.tr, number: ord(table))
  menuPage(lettering, game, menu)

func addRow(page: var Page; game: Game; competition: CompetitionId; table: PlayerTable;
            row: RankedPlayer; line: int; place: string) =
  ## One player, with their club, or their country in international matches.
  let cells = columns.cells(line)
  let player = game.players[row.player]
  let team = if game.competitions[competition].kind == international: player.nation
             else: player.club
  page.addNumber(cells[0], place)
  page.addTarget(firstPlayerTarget + 2 * line, cells[1], player = some(row.player))
  let isOwn = player.club.isSome and game.isLedByHuman(player.club.get)
  page.writeLeft(cells[1], " " & player.fullName, style(large, if isOwn: softYellow else: silver))
  page.addTarget(firstPlayersClubTarget + 2 * line, cells[2], club = team)
  if team.isSome:
    page.writeLeft(cells[2], " " & game.clubs[team.get].englishShortName, style(medium, lightCyan))
  page.addValue(cells[3], if table == byRating: row.value.describeRating else: $row.value)

func playerTablePage*(lettering: Lettering; game: Game; competition: CompetitionId;
                      table: PlayerTable; rows: seq[RankedPlayer]; pages: Pages;
                      writesWrongPlaces = false): Page =
  ## A page of a table.
  result = listPage(lettering, game, game.describeKind(competition),
                    game.competitions[competition].colors, playerTitles[table].tr, pages)
  let shown = pages.rowsShown(rows.len)
  for i in shown:
    result.addRow(game, competition, table, rows[i], i - shown.a,
                  (i + 1).ordinal(isWrongFrom111 = writesWrongPlaces))

func emptyPlayerTable*(game: Game; id: CompetitionId): Message =
  let text = tr"No table to view"
  template shared(typical: FamousCompetition): Message =
    Message(heading: game.describeKind(id), isLine: true, text: text,
            colors: some(game.competitions[game.famous[typical]].colors))
  case game.competitions[id].kind
  of international: shared(worldCup)
  of european: shared(championsLeague)
  of league, domesticCup: Message(competition: some(id), text: text, isLine: true)
