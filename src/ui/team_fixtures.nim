## The page of all matches of a team in a season, or of all its days.

import std/options
import ../sim/games
import ../sim/clubs/home_grounds
import ../sim/matches/matches
import bars, colors, day_fixtures, languages, months, page, round_names, wording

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
  listArea = area(10, 85, 621, 322)
  listMargin = 2
  viewArea = area(10, 414, 621, 31)
  columnWeights = [5, 10, 2, 1, 12, 2]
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
  page.addShade(listArea)
  let lines = listArea.inside(listMargin).rows(daysPerPage)
  var gaps = 0
  for row, day in view.days:
    var line = lines[row]
    if view.kind == wholeSeason and day.date.weekday == sunday and row > 0:
      let y = line.y + gaps + weekGap div 2
      page.addDashes(weekLineStart, y, weekLineEnd, cyan)
      gaps += weekGap
    line.y += gaps
    let columns = line.columns(columnWeights)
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
