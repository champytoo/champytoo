## The pages about a competition: what it is, who is seeded and was drawn, and who won it before.

import std/options
import ../sim/[games, teams]
import ../sim/competitions/[competition_ranks, cup_draws, european_cups, rounds]
import display, languages, list_pages, names, page, page_parts, wording

# --- Competition info ---
# The page about a competition, from which all others about it can be reached.

type
  CompetitionTopic* = enum
    ## What the player can look at, by the numbers of the buttons.
    nextFixtures, lastResults, wholeDraw, tables, seededTeams, europeanPlaces, automaticQualifiers,
    earlierWinners, playerTables, teamForm, attendance
  Missing* = enum
    ## What a competition may not have yet.
    noSeededTeams, noFixtures, noResults, noTables

const
  fewTeams = 4 ## below that there is nothing to draw
  seeded = {worldCup, worldCupQualifiers, europeanChampionship, europeanQualifiers, championsLeague,
            cupWinnersCup, uefaCup}
  ofCountries = {worldCup, worldCupQualifiers, europeanChampionship, europeanQualifiers}
  withoutWinner = {internationalFriendlies, under21Matches, worldCupQualifiers, europeanQualifiers}

func listTopics(game: Game; id: CompetitionId; teamsInDraw: int;
                forgetsDutch: bool): seq[CompetitionTopic] =
  ## What there is to see about a competition.
  template competition: untyped = game.competitions[id]
  let isDivision = competition.kind == league and id != game.famous[dutchPlayoffs]
  let conditions: array[CompetitionTopic, bool] = [
    nextFixtures: true, lastResults: true,
    wholeDraw: game.isDrawn(id, forgetsDutch) and teamsInDraw >= fewTeams,
    tables: competition.groups > 0, seededTeams: game.isOneOf(id, seeded),
    europeanPlaces: id == game.famous[uefaCup],
    automaticQualifiers: game.isOneOf(id, ofCountries),
    earlierWinners: not game.isOneOf(id, withoutWinner) and not game.isPlayoff(id),
    playerTables: isDivision, teamForm: isDivision, attendance: isDivision]
  result = @[]
  for topic, isShown in conditions:
    if isShown: result.add topic

func describe(game: Game; id: CompetitionId; topic: CompetitionTopic): string =
  case topic
  of nextFixtures: tr"Next Fixtures"
  of lastResults: tr"Last Results"
  of wholeDraw:
    let round = game.round(id, game.competitions[id].currentRound)
    tr("{round} Draw", round = round.name(fullStageForm))
  of tables:
    if game.competitions[id].kind == league and id != game.famous[dutchPlayoffs]: tr"League Table"
    else: tr"Group Tables"
  of seededTeams: tr"Seeded Teams"
  of europeanPlaces: tr"UEFA Allocation"
  of automaticQualifiers: tr"Automatic Qualifiers"
  of earlierWinners: tr"Competition History"
  of playerTables: tr"Player Tables"
  of teamForm: tr"Team Form"
  of attendance: tr"Club Attendance"

func competitionPage*(lettering: Lettering; game: Game; id: CompetitionId; photo: Photo;
                      teamsInDraw: int; forgetsDutch = false): Page =
  ## The buttons that lead to all else.
  var menu = Menu(photo: photo, title: game.competitions[id].name,
                  colors: game.competitions[id].colors, subtitle: tr"Competition Info")
  for topic in game.listTopics(id, teamsInDraw, forgetsDutch):
    menu.items.add MenuItem(text: game.describe(id, topic), number: ord(topic))
  menuPage(lettering, game, menu)

func qualifiersNews*(game: Game; id: CompetitionId; holder: Option[ClubId]): Message =
  ## Which countries need not qualify.
  template name(country: Option[ClubId]): string = game.clubs[country.get].englishLongName
  let host = game.competitions[id].host
  let isAlone = id == game.famous[europeanChampionship] or
    id == game.famous[worldCup] and host == holder
  result = Message(competition: some(id), title: tr"Automatic Qualifiers")
  result.text = if isAlone:
    tr("{host} qualify as the host nation. There are no other automatic qualifiers.",
       host = host.name)
  else: tr("{host} qualify as the host nation, and {holder} as competition holders.",
           host = host.name, holder = holder.name)

func nothingFound*(id: CompetitionId; missing: Missing): Message =
  let text = case missing
    of noSeededTeams: tr"No seeded teams found"
    of noFixtures: tr"No fixtures found"
    of noResults: tr"No results found"
    of noTables: tr"No tables found"
  Message(competition: some(id), text: text, isLine: true)

# --- Seeds and places ---
# The seeded teams of a competition, and how many places in Europe each country has. Both are lists
# in two columns.

const
  seedWeights = [2, 10, 2]
  countryWeights = [2, 10, 3]
  firstSeedTarget = 2
  bothColumns = 2 * rowsPerPage
  thousand = 1000

func cellsOf(weights: array[3, int]; i, inFirst: int): seq[Area] =
  ## The cells of an item, if so many are in the first column.
  if i < inFirst: (@weights & @weights).cells(i)[0 .. 2]
  else: (@weights & @weights).cells(i - inFirst)[3 .. 5]

func addSeed(page: var Page; game: Game; isEuropean: bool; team: ClubId; i: int;
             cells: seq[Area]) =
  ## One of the seeded teams. Only in European competitions their countries are shown.
  page.addNumber(cells[0], $(i + 1))
  var name = cells[1]
  if not isEuropean: name.width += cells[2].width
  page.addTarget(firstSeedTarget + i, name, club = some(team))
  page.writeLeft(name, " " & game.clubs[team].englishShortName, style(large, silver))
  if isEuropean: page.writeCentered(cells[2], [game.countryCode(team)], style(small, orange))

func nameSeeds(group: range[1 .. 10]): string =
  ## Those who are drawn from the same pot.
  case group
  of 1: tr"First Seeds"
  of 2: tr"Second Seeds"
  of 3: tr"Third Seeds"
  of 4: tr"Fourth Seeds"
  of 5: tr"Fifth Seeds"
  of 6: tr"Sixth Seeds"
  of 7: tr"Seventh Seeds"
  of 8: tr"Eighth Seeds"
  of 9: tr"Ninth Seeds"
  of 10: tr"Tenth Seeds"

func seedsPage*(lettering: Lettering; game: Game; competition: CompetitionId; seeds: seq[Seed];
                pages: Pages): Page =
  ## A group of seeds.
  let subtitle = if pages.count > 1: nameSeeds(pages.shown) else: tr"Seeded Teams"
  result = listPage(lettering, game, competition, subtitle, pages)
  let teams = seeds.seedsOf(pages.shown)
  for i, team in teams:
    result.addSeed(game, game.competitions[competition].kind == european, team, i,
                   seedWeights.cellsOf(i, teams.len div 2))

func countCountryPages*(countries: int): int = countries.countPages(bothColumns)

func describePoints(points: int): string =
  ## Such as `61.255`.
  $(points div thousand) & "." & ($(thousand + points mod thousand))[1 .. ^1]

func europeanPlacesPage*(lettering: Lettering; game: Game; countries: seq[EuropeanCountry];
                         pages: Pages): Page =
  ## How many places in the UEFA Cup each country has, the best one first, and its points.
  let cup = game.famous[uefaCup]
  let title = tr("{competition} Allocation", competition = game.competitions[cup].name)
  result = listPage(lettering, game, title, game.competitions[cup].colors,
                    tr("Season {season}", season = game.season.describeSeason), pages)
  let shown = pages.rowsShown(countries.len, bothColumns)
  for i in shown:
    let cells = countryWeights.cellsOf(i - shown.a, rowsPerPage)
    result.addNumber(cells[0], $countries[i].places)
    result.writeLeft(cells[1], " " & game.clubs[countries[i].country].englishShortName,
                     style(large, silver))
    result.addValue(cells[2], countries[i].points.describePoints)

# --- Past finals ---
# The page with the winners of a competition in earlier years.

const
  lines = rowsPerPage + 2 ## with the header, and half a line above and below the others
  headers = [english"Winners", english"Runners up", english"Host nation"]
  firstFinalistTarget = 2 ## those of the next row are three higher

func addRow(page: var Page; game: Game; final: PastFinal; cells: seq[Area]; line: int) =
  ## How it ended in one year.
  page.addNumber(cells[0], $final.year)
  let teams = [(final.winner, if final.isShared: silver else: lightCyan), (final.runnerUp, silver),
               (final.host, orange)]
  for i, cell in cells[1 .. ^1]:
    let (team, color) = teams[i]
    page.addTarget(firstFinalistTarget + headers.len * line + i, cell, club = team)
    if team.isSome:
      page.writeLeft(cell, " " & game.clubs[team.get].englishShortName, style(large, color))

func pastFinalsPage*(lettering: Lettering; game: Game; competition: CompetitionId;
                     finals: seq[PastFinal]; pages: Pages): Page =
  ## A dozen of the years, the latest first.
  let weights = if game.competitions[competition].kind == international: @[1, 4, 4, 4]
                else: @[1, 4, 4]
  result = listPage(lettering, game, competition, tr"Competition History", pages, isCounted = false)
  let header = weights.headerCells(lines)
  for i, cell in header[1 .. ^1]:
    result.addBox(cell, box(lightGray))
    result.writeLeft(cell, " " & headers[i].tr, style(small, black).onBox(lightGray))
  let shown = pages.rowsShown(finals.len)
  for i in shown:
    var cells = weights.cells(i - shown.a + 1, lines)
    for cell in cells.mitems: cell.height = header[0].height # all rows are as high as the first
    result.addRow(game, finals[i], cells, i - shown.a)

func noPastFinals*(competition: CompetitionId): Message =
  Message(competition: some(competition), text: tr"No history available", isLine: true)

# --- Draw page ---
# The page with everybody that was drawn for a round of a cup.

type SideCells = object
  ## Where one of the two teams of a match goes.
  code, name, country: Area

const
  drawWeights = [3, 1, 10, 3, 3, 10, 3, 1, 3]
  versus = 4 ## the cell between the teams
  firstDrawnTarget = 2 ## those of the next row are two higher

func nameContender(game: Game; contender: Contender): string =
  ## Its name, or two while a replay has to decide.
  result = game.clubs[contender.team.get].englishShortName
  if contender.other.isSome:
    result.add "/" & game.clubs[contender.other.get].englishShortName

func isOwn(game: Game; contender: Contender): bool =
  ## Does a person lead the team, or one of both?
  for team in [contender.team, contender.other]:
    if team.isSome and game.isLedByHuman(team.get): return true
  false

func addContender(page: var Page; game: Game; kind: CompetitionKind; contender: Contender;
                  number: int; cells: SideCells) =
  ## A team, with its division in a domestic cup and its country in a European one.
  let isDecided = contender.team.isSome and contender.other.isNone
  var code = ""
  if isDecided and kind in {league, domesticCup}:
    let division = game.clubs[contender.team.get].division
    if division.isSome: code = game.competitions[division.get].code
  page.addTextBox(cells.code, code, style(tiny, cyan), box(darkBlue))
  if contender.team.isNone: return
  var name = cells.name
  if kind != european: name.width += cells.country.width
  if isDecided: page.addTarget(number, name, club = contender.team)
  page.writeLeft(name, game.nameContender(contender),
                 style(large, if game.isOwn(contender): softYellow else: silver))
  if isDecided and kind == european:
    page.writeCentered(cells.country, [game.countryCode(contender.team.get)], style(small, orange))

func drawPage*(lettering: Lettering; game: Game; competition: CompetitionId; ties: seq[Tie];
               pages: Pages): Page =
  ## A dozen of the matches.
  let number = game.competitions[competition].currentRound
  let name = game.round(competition, number).name(fullStageForm)
  let subtitle = if game.isFinal(competition, number): trCount(1, "{round} Fixture",
                                                               "{round} Fixtures", round = name)
                 else: tr("{round} Draw", round = name)
  result = listPage(lettering, game, competition, subtitle, pages)
  let kind = game.competitions[competition].kind
  let shown = pages.rowsShown(ties.len)
  for i in shown:
    let line = i - shown.a
    let cells = drawWeights.cells(line)
    result.addContender(game, kind, ties[i].home, firstDrawnTarget + 2 * line,
                        SideCells(code: cells[0], name: cells[2], country: cells[3]))
    result.writeCentered(cells[versus], ["v"], style(large, lightCyan))
    result.addContender(game, kind, ties[i].away, firstDrawnTarget + 2 * line + 1,
                        SideCells(code: cells[8], name: cells[5], country: cells[6]))
