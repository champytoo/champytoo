## The pages with matches: those of a day, and those of a team.

import std/options
import ../sim/[games, teams]
import ../sim/clubs/neighbors
import ../sim/competitions/competition_ranks
import ../sim/matches/matches
import colors, languages, match_news, names, page, page_parts, wording

# --- Day fixtures ---
# The page of the matches of a day, played or not.

type
  ListedMatch* = object
    ## A match with what the list says about it.
    fixture*: Fixture
    marks*: array[MatchSide, string] ## the place in the table, the group or the division
    firstLeg*: Option[array[MatchSide, int]] ## what each team scored in it, if this is the second
  DayButtons* = enum
    ## What is above the list.
    tableButton, dateButtons
  DayPart* = Slice[int]
    ## The matches of a day that are together on a page.
  DayView* = object
    date*: Date
    part*: seq[ListedMatch] ## of one round of a competition
    page*, pageCount*: int
    rows*: int ## that the page is divided into, without the one that stays free
    buttons*: DayButtons
  DayTarget* = enum
    ## The kinds of targets, with their first number.
    previousPage = 0, nextPage = 1, viewTable = 2, earlierDate = 3, laterDate = 4,
    homeTeam = 10, toBeShown = 30, report = 50, awayTeam = 70

const
  targetsOfKind* = 20
  mostRows = 12
  dayArea = area(20, 120, 601, 301)
  listMargin = 2
  dayWeights = [5, 3, 19, 6, 1, 6, 1, 19, 6, 3, 5]
  buttonHeight = 21
  (tableWidth, datesWidth) = (101, 141)
  buttonTop = 57
  earlyStages = {preliminaryRound .. sixthRound}
  under21Ending = " U21"
  dateRight = 635
  (dateRowHeight, dateRowStep) = (13, 12)

func isElsewhere(game: Game; fixture: Fixture): bool =
  ## Is it worth saying where the match is?
  let home = fixture.teams[homeSide]
  fixture.ground != home and not game.isNational(home) or
    fixture.competition in [game.famous[worldCup], game.famous[europeanChampionship]]

func countRows(game: Game; fixtures: openArray[Fixture]): int =
  ## The rows that matches take: a second one to say where a match is.
  result = 0
  for fixture in fixtures: result += (if game.isElsewhere(fixture): 2 else: 1)

func splitDay*(game: Game; fixtures: seq[Fixture]): seq[DayPart] =
  ## Which matches of a sorted day are on which page: those of the same round, as many as fit.
  var start = 0
  result = @[]
  for i, fixture in fixtures:
    let isSameRound = (fixture.competition, fixture.round) ==
                      (fixtures[start].competition, fixtures[start].round)
    if not isSameRound or game.countRows(fixtures[start .. i]) > mostRows:
      result.add start .. i - 1
      start = i
  if fixtures.len > 0: result.add start .. fixtures.high

func countRoom*(game: Game; fixtures, last: seq[Fixture]): int =
  ## How many rows a page is divided into. On all pages of a day they are a little higher the more
  ## matches after the first one of the `last` page say where they are, as long as all have room.
  let others = last[1 .. ^1]
  max(mostRows + others.len - game.countRows(others), game.countRows(fixtures) - 1)

func findRow*(matches: seq[ListedMatch]; game: Game; wanted: int): ListedMatch =
  ## The match on a row of the page.
  var row = 0
  for match in matches:
    if row == wanted: return match
    row += game.countRows([match.fixture])
  ListedMatch()

func describeRound(round: CompetitionRound; isPlayed: bool; count: int): string =
  ## What the page shows, such as `Third Round Results` or `Semi Final Replays`.
  if round.stage in {noStage, friendlyMatch}:
    if isPlayed: trCount(count, "Result", "Results") else: trCount(count, "Fixture", "Fixtures")
  elif round.leg == singleMatch and round.stage in earlyStages:
    let name = round.name(fullForm)
    if isPlayed: trCount(count, "{round} Result", "{round} Results", round = name)
    else: trCount(count, "{round} Fixture", "{round} Fixtures", round = name)
  else: round.name(fullForm, count)

func shownName(game: Game; team: ClubId; competition: CompetitionId): string =
  ## The name of a team in a list. Among the young, all are under 21.
  result = game.clubs[team].englishShortName
  if competition == game.famous[under21Matches]: result.setLen(result.len - under21Ending.len)

func countryCode*(game: Game; team: ClubId): string =
  ## Three letters for the country of a club, such as `(Eng)`; nothing for a team without one.
  let nation = game.clubs[team].nation
  if nation.isSome: "(" & game.clubs[nation.get].englishShortName.substr(0, 2) & ")" else: ""

func addTeam(page: var Page; game: Game; match: ListedMatch; side: MatchSide; number: int;
             nameArea, countryArea: Area) =
  ## The name of a team, which leads to its page.
  let team = match.fixture.teams[side]
  let hasCountry = game.competitions[match.fixture.competition].kind == european
  var nameArea = nameArea
  if not hasCountry: nameArea.width += countryArea.width
  page.addTarget(number, nameArea, club = some(team))
  let color = if game.isLedByHuman(team): softYellow else: silver
  page.writeLeft(nameArea, game.shownName(team, match.fixture.competition), style(large, color))
  if hasCountry:
    page.writeCentered(countryArea, [game.countryCode(team)], style(small, orange))

func describeScore(goals: array[MatchSide, int]): string =
  ## Such as ` 2:1 `, where all colons are below each other.
  func pad(goals: int): string = (if goals < 10: " " else: "")
  $goals[homeSide] & pad(goals[homeSide]) & ":" & pad(goals[awaySide]) & $goals[awaySide]

func addScore(page: var Page; fixture: Fixture; row: int; columns: openArray[Area]) =
  ## The goals, with an `a` or a `p` next to the team that won by away goals or penalties. Before
  ## the match, whether it is to be shown.
  if not fixture.isPlayed:
    page.addTarget(ord(toBeShown) + row, columns[1])
    if fixture.isToBeShown: page.writeCentered(columns[1], [tr"View"], style(small, softYellow))
    else: page.writeCentered(columns[1], ["v"], style(large, lightCyan))
    return
  page.addTarget(ord(report) + row, columns[1])
  page.writeCentered(columns[1], [fixture.goals.describeScore], style(large, lightCyan))
  let (column, mark) = case fixture.decision
    of undecided: return
    of homeByAwayGoals: (0, "a")
    of homeByPenalties: (0, "p")
    of awayByAwayGoals: (2, "a")
    of awayByPenalties: (2, "p")
  page.writeCentered(columns[column], [mark], style(small, lightCyan))

func addMark(page: var Page; match: ListedMatch; side: MatchSide; markArea, goalArea: Area) =
  ## What says how good a team is, and its goals in both legs.
  if match.firstLeg.isSome:
    let goals = match.firstLeg.get[side] +
      (if match.fixture.isPlayed: match.fixture.goals[side] else: 0)
    page.writeCentered(goalArea, [$goals], style(large, softYellow))
  page.addBox(markArea, box(darkBlue))
  page.writeCentered(markArea, [match.marks[side]], style(tiny, cyan).onBox(darkBlue))

func addMatch(page: var Page; game: Game; match: ListedMatch; row: int; line: Area) =
  ## One line of the list.
  let columns = line.columns(dayWeights)
  page.addMark(match, homeSide, columns[0], columns[1])
  page.addTeam(game, match, homeSide, ord(homeTeam) + row, columns[2], columns[3])
  page.addScore(match.fixture, row, columns[4 .. 6])
  page.addTeam(game, match, awaySide, ord(awayTeam) + row, columns[7], columns[8])
  page.addMark(match, awaySide, columns[10], columns[9])

func addMatches(page: var Page; game: Game; view: DayView) =
  page.addShade(dayArea)
  let rows = dayArea.inside(listMargin).rows(view.rows + 1)
  var row = 0
  for match in view.part:
    var line = rows[row]
    line.y += rows[0].height div 2
    page.addMatch(game, match, row, line)
    inc row
    if game.isElsewhere(match.fixture):
      let columns = rows[row].columns(dayWeights)
      let place = area(columns[2].x, columns[2].y + rows[1].height div 2,
                       columns[5].x + columns[5].width - columns[2].x, columns[2].height)
      page.writeLeft(place, game.describeGround(match.fixture.ground,
                     match.fixture.teams[homeSide]), style(small, darkOrange))
      inc row

func addOtherDate(page: var Page; view: DayView) =
  ## Say which day it is, if it is not today.
  let texts = [if view.part[0].fixture.isPlayed: tr"PLAYED" else: tr"TO BE PLAYED",
               view.date.shortDate]
  var width = 0
  for text in texts: width = max(width, page.lettering.width(text, tiny) + 10)
  for i, text in texts:
    page.writeCentered(area(dateRight - width, buttonTop + i * dateRowStep, width, dateRowHeight),
                       [text], style(tiny, silver))

func addTopButtons(page: var Page; game: Game; view: DayView) =
  case view.buttons
  of tableButton:
    if game.isInTable(view.part[0].fixture.competition, view.part[0].fixture.round):
      page.addBar(area(0, buttonTop, tableWidth, buttonHeight),
                  [barButton(some(ord(viewTable)), @[tr"View Table"], tiny)])
  of dateButtons:
    page.addBar(area(0, buttonTop, datesWidth, buttonHeight),
                [barButton(some(ord(earlierDate)), @[tr"<< Date"], tiny),
                 barButton(some(ord(laterDate)), @[tr"Date >>"], tiny)])

func dayPage*(lettering: Lettering; game: Game; view: DayView): Page =
  ## One page of the matches of a day.
  let first = view.part[0].fixture
  template competition: untyped = game.competitions[first.competition]
  result = newPage(lettering)
  result.addTitle(competition.name, competition.colors)
  result.addSubtitle(game.round(first.competition, first.round).describeRound(
    first.isPlayed, view.part.len))
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if view.pageCount > 1: result.addPageCount(view.page, view.pageCount)
  if some(view.date) != game.today: result.addOtherDate(view)
  result.addBottom(ord(previousPage), ord(nextPage))
  result.addTopButtons(game, view)
  result.addMatches(game, view)
  if view.buttons == dateButtons: result.opening.screen = "Days" # to go through with one button

# --- Team fixtures ---
# The page of all matches of a team in a season, or of all its days.

type
  CalendarView* = enum
    playedDays, wholeSeason
  DayUse* = enum
    ## What a team can do on a day.
    busyDay ## it has a match
    freeDay
    unsuitableDay ## no friendly match can be on it
    refusedDay ## the chosen opponent cannot or does not want to play
    offeredDay ## it wants to
  TeamDay* = object
    date*: Date
    fixture*: Option[Fixture]
    use*: DayUse
  TeamView* = object
    team*: ClubId
    kind*: CalendarView
    opponent*: Option[ClubId] ## for a friendly match
    isManaged*: bool ## by a person, who can arrange friendly matches
    days*: seq[TeamDay] ## those on this page
    page*, pageCount*: int
  TeamTarget* = enum
    ## The kinds of targets, with their first number.
    printButton = 0, homeButton = 1, awayButton = 2, cancelButton = 3, playedDaysButton = 4,
    wholeSeasonButton = 5, previousScreen = 6, nextScreen = 7, opponentName = 10, matchReport = 30,
    offeredMatch = 50

const
  daysPerPage* = 15
  printArea = area(0, 57, 71, 21)
  friendlyArea = area(430, 57, 210, 21)
  teamArea = area(10, 85, 621, 322)
  viewArea = area(10, 414, 621, 31)
  teamWeights = [5, 10, 2, 1, 12, 2]
  weekGap = 4 ## with a line in it
  (weekLineStart, weekLineEnd) = (12, 628)

func describe(day: TeamDay; game: Game; view: TeamView): string =
  ## What the page says about a day without a match.
  let opponent = if view.opponent.isSome: game.clubs[view.opponent.get].englishShortName else: ""
  case day.use
  of busyDay: ""
  of freeDay: tr"No fixture"
  of unsuitableDay: tr"Free date, but unsuitable for friendly"
  of refusedDay: tr("Free date, but {opponent} are unavailable", opponent = opponent)
  of offeredDay: tr("Free date for friendly with {opponent}", opponent = opponent)

func otherSide*(fixture: Fixture; team: ClubId): MatchSide =
  ## Where the opponent of a team is.
  if fixture.teams[homeSide] == team: awaySide else: homeSide

func describeGround(game: Game; fixture: Fixture; team: ClubId): string =
  ## Home, away or on neutral ground, for the team.
  if game.isAtHome(team, fixture.ground): "H"
  elif game.isAtHome(fixture.teams[fixture.otherSide(team)], fixture.ground): "A"
  else: "N"

func addFixture(page: var Page; game: Game; fixture: Fixture; team: ClubId; row: int;
                columns: seq[Area]) =
  ## The opponent, whose page a click opens, where the match is, its competition and the goals.
  let side = fixture.otherSide(team)
  let opponent = fixture.teams[side]
  let isEuropean = game.competitions[fixture.competition].kind == european
  var nameArea = columns[1]
  if not isEuropean: nameArea.width += columns[2].width
  page.addTarget(ord(opponentName) + row, nameArea, club = some(opponent))
  page.writeLeft(nameArea, " " & game.shownName(opponent, fixture.competition),
                 style(large, silver))
  if isEuropean:
    page.writeCentered(columns[2], [game.countryCode(opponent)], style(small, orange))
  page.writeCentered(columns[3], [game.describeGround(fixture, team)], style(small, gold))
  page.writeLeft(columns[4], " " & game.nameRound(fixture.competition, fixture.round, shortForm),
                 style(medium, cyan))
  let own = if side == awaySide: homeSide else: awaySide
  let score = if fixture.isPlayed: $fixture.goals[own] & ":" & $fixture.goals[side] else: "---"
  page.addButton(columns[5], [score], number = (
    if fixture.isPlayed: some(ord(matchReport) + row) else: none(int)),
    style = style(small, black), box = box(gray))

func addFreeDay(page: var Page; game: Game; view: TeamView; day: TeamDay; row: int;
                columns: seq[Area]) =
  ## Whether a friendly match can be on the day.
  let area = area(columns[1].x, columns[1].y,
                  columns[4].x + columns[4].width - columns[1].x, columns[1].height)
  if day.use == offeredDay: page.addTarget(ord(offeredMatch) + row, area)
  let color = if day.use in {unsuitableDay, refusedDay}: paleGray else: silver
  page.writeLeft(area, " " & day.describe(game, view), style(medium, color))
  page.addBox(columns[5], box(gray))
  page.writeCentered(columns[5], ["---"], style(small, black).onBox(gray))

func addDays(page: var Page; game: Game; view: TeamView) =
  ## One line for each day. Before each week of the whole season is a gap.
  page.addShade(teamArea)
  let lines = teamArea.inside(listMargin).rows(daysPerPage)
  var gaps = 0
  for row, day in view.days:
    var line = lines[row]
    if view.kind == wholeSeason and day.date.weekday == sunday and row > 0:
      let y = line.y + gaps + weekGap div 2
      page.addDashes(weekLineStart, y, weekLineEnd, cyan)
      gaps += weekGap
    line.y += gaps
    let columns = line.columns(teamWeights)
    let (color, background) = if some(day.date) == game.today: (black, lightGray)
                              else: (cyan, darkBlue)
    page.addBox(columns[0], box(background))
    page.writeCentered(columns[0], [day.date.weekday.trName & " " & day.date.shortDate],
                       style(small, color).onBox(background))
    if day.fixture.isSome: page.addFixture(game, day.fixture.get, view.team, row, columns)
    else: page.addFreeDay(game, view, day, row, columns)

func cancelBarButton(isCancelling: bool): BarButton =
  let (color, background) = if isCancelling: (black, white) else: (white, gray)
  barButton(some(ord(cancelButton)), @[tr"Cancel"], tiny, color, background)

func cancelButtonAlone*(lettering: Lettering; isCancelling: bool): Page =
  ## The button that lets clicks call off matches, to draw it anew. It looks pressed or not, but a
  ## click on it is shown in its usual color.
  let button = cancelBarButton(isCancelling)
  result = newPage(lettering)
  result.addButton(friendlyArea.columns(3)[2], button)
  result.targets[0].box = some(box(gray))

func addViewButtons(page: var Page; shown: CalendarView) =
  ## The choice between the two kinds of this page.
  func button(kind: CalendarView; target: TeamTarget; text: string): BarButton =
    let (color, background) = if kind == shown: (softYellow, darkGray) else: (silver, gray)
    barButton(some(ord(target)), text.inRows, tiny, color, background)
  page.addBar(viewArea, [button(playedDays, playedDaysButton, tr"Fixtures And Results"),
                         button(wholeSeason, wholeSeasonButton, tr"Full Season Calendar")])

func teamFixturesPage*(lettering: Lettering; game: Game; view: TeamView): Page =
  template club: untyped = game.clubs[view.team]
  result = newPage(lettering)
  result.addTitle(tr("{club} Fixtures {season}", club = club.englishLongName,
                     season = describeSeason(game.season)),
                  club.homeColors)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if view.pageCount > 1: result.addPageCount(view.page, view.pageCount)
  result.addBar(printArea, [barButton(some(ord(printButton)), @[tr"Print"], tiny)])
  if view.kind == wholeSeason and view.isManaged:
    let home = tr("Home", context = "where a match is")
    let away = tr("Away", context = "where a match is")
    result.addBar(friendlyArea, [barButton(some(ord(homeButton)), @[home], tiny),
                                 barButton(some(ord(awayButton)), @[away], tiny),
                                 cancelBarButton(isCancelling = false)])
  result.addDays(game, view)
  result.addViewButtons(view.kind)
  result.addBottom(ord(previousScreen), ord(nextScreen))
