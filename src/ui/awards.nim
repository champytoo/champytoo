## The awards of the seasons, and the managers of the month.

import std/[options, sequtils, strutils]
import ../sim/games
import ../sim/competitions/awards
import languages, list_pages, names, page, page_parts, wording
from menus import managersPhoto

# --- Awards ---
# The awards of the seasons: those of this one, and who won each of them before.

type
  AwardsView* = enum
    ## What the page can show, in the order of its buttons.
    thisSeason, pastEuropean, pastByWriters, pastByPlayers, pastToYoungPlayers, pastManagers,
    pastTopScorers, pastFairPlay
  AwardRow = object
    ## An award of this season with its winner.
    award, winner, club: string

const
  nextCountryTarget* = 8
  (laterSeasons*, earlierSeasons*) = (9, 10) ## turn the pages about the past
  awardsPhoto = Photo(file: "trophy2.pcx")
  viewButtons: array[AwardsView, Text] = [
    english"This Year's Awards", english"Past European Awards",
    english"Past Football Writers' Awards", english"Past PFA Awards",
    english"Past PFA Young Player Awards", english"Past Manager Awards",
    english"Past Top Goalscorers", english"Past Fair Play Awards"]
  buttonBars = [(area: area(10, 65, 621, 31), views: thisSeason .. pastByPlayers),
                (area: area(10, 414, 621, 31), views: pastToYoungPlayers .. pastFairPlay)]
  bottomWeights = [4, 1]
  bottomWithPages = [1, 3, 1, 1]
  listArea = area(20, 99, 601, 312)
  listMargin = 2
  thisSeasonWeights = [2, 1, 1]
  thisSeasonRows = 15
  pastWeights = [1, 4, 5]
  yearWeight = 4 ## of the seasons, next to
  divisionWeight = 9
  indent = "  "
  seasonsPerPage* = 15 ## of the pages about the past
  playerAwards: array[PlayerAward, Text] = [
    english"Football Writers' Footballer Of The Year", english"PFA Player Of The Year",
    english"PFA Young Player Of The Year"]

func adjective(country: Country): string =
  ## What belongs to a country is called so.
  case country
  of england: tr("English", context = "a league or its awards")
  of scotland: tr("Scottish", context = "a league or its awards")
  of germany: tr("German", context = "a league or its awards")
  of france: tr("French", context = "a league or its awards")
  of italy: tr("Italian", context = "a league or its awards")
  of spain: tr("Spanish", context = "a league or its awards")
  of netherlands: tr("Dutch", context = "a league or its awards")
  of belgium: tr("Belgian", context = "a league or its awards")
  of portugal: tr("Portuguese", context = "a league or its awards")

func countryBar(next: Option[Country]): tuple[buttons: seq[BarButton], weights: seq[int]] =
  ## The buttons at the bottom: to leave, and to see the next country if there is one.
  result.buttons.add doneButton
  if next.isSome:
    result.buttons.add barButton(some(nextCountryTarget),
                                 tr("{country} League", country = next.get.adjective).inRows, tiny)
    result.weights = @bottomWeights

func addViewButtons(page: var Page; shown: AwardsView) =
  for bar in buttonBars:
    var tabs: seq[Tab]
    for view in bar.views: tabs.add (ord(view), viewButtons[view].tr.inRows)
    page.addTabs(bar.area, tabs, ord(shown))

func describe(game: Game; award: string; winner: Winner): AwardRow =
  AwardRow(award: award, winner: winner.fullName,
           club: game.clubs[winner.club].englishShortName)

func listAwards(game: Game; awards: AnnualAwards; country: Country): seq[AwardRow] =
  ## All awards of a season.
  template divisions: untyped = game.leagues[country].divisions
  let ours = awards.countries[country]
  result.add game.describe(tr"European Footballer Of The Year", awards.european)
  for award, winner in ours.players: result.add game.describe(playerAwards[award].tr, winner)
  for i, division in ours.divisions:
    let name = tr("{division} Manager Of The Year", division = game.competitions[divisions[i]].name)
    result.add game.describe(name, division.manager)
  for i, division in ours.divisions:
    let name = tr("{division} Top Goalscorer", division = game.competitions[divisions[i]].name)
    var row = game.describe(name, division.topScorer)
    row.winner = align($division.goals, 2) & " - " & row.winner
    result.add row
  result.add AwardRow(award: tr"FA Fair Play Award",
                      winner: game.clubs[ours.fairPlay].englishLongName)

func addThisSeason(page: var Page; game: Game; awards: AnnualAwards; country: Country) =
  ## All awards of this season, which have no winners until it is over.
  let rows = game.listAwards(awards, country)
  for number, line in listArea.rows(thisSeasonRows):
    let row = if number in 1 .. rows.len: rows[number - 1] else: AwardRow()
    let texts = if awards.isGiven: @[row.award, row.winner, row.club] else: @[row.award]
    for i, column in line.columns(thisSeasonWeights):
      page.addPanel(column)
      if i < texts.len:
        page.writeLeft(column, indent & texts[i],
                       style(small, if i == 0: gold else: silver).onShade)

func countSeasonPages*(game: Game): int =
  ## How many pages are needed for all seasons of the game.
  countPages(game.season - game.firstSeason + 1, seasonsPerPage)

func yearsAgo*(pages: Pages; row: int): int = (pages.shown - 1) * seasonsPerPage + row
  ## Which season is in a row, counted from this one back.

func addSeasons*(page: var Page; game: Game; pages: Pages; places: seq[Area];
                 byLastYear = false) =
  ## The names of the seasons, back to the first one of the game, or only the years they end in.
  for row, place in places:
    let season = game.season - pages.yearsAgo(row)
    let name = if season < game.firstSeason: ""
               elif byLastYear: $(season + 1)
               else: describeSeason(season)
    page.addNumber(place, name)

iterator given(years: seq[AnnualAwards]; pages: Pages): (int, AnnualAwards) =
  ## The row and the awards of each season that is on the page and has some.
  for row in 0 ..< seasonsPerPage:
    let yearsAgo = pages.yearsAgo(row)
    if yearsAgo < years.len and years[yearsAgo].isGiven: yield (row, years[yearsAgo])

func addPastPlayers(page: var Page; game: Game; years: seq[AnnualAwards]; pages: Pages;
                    country: Country; view: range[pastEuropean .. pastFairPlay]) =
  ## Who won one award in each season.
  let rows = listArea.inside(listMargin).rows(seasonsPerPage)
  page.addSeasons(game, pages, rows.mapIt(it.columns(pastWeights)[0]))
  for row, awards in years.given(pages):
    let columns = rows[row].columns(pastWeights)
    let ours = awards.countries[country]
    var row: AwardRow
    case view
    of pastEuropean: row = game.describe("", awards.european)
    of pastByWriters: row = game.describe("", ours.players[byWriters])
    of pastByPlayers: row = game.describe("", ours.players[byPlayers])
    of pastToYoungPlayers: row = game.describe("", ours.players[toYoungPlayer])
    of pastFairPlay: row.winner = game.clubs[ours.fairPlay].englishLongName
    of pastManagers, pastTopScorers: discard
    page.writeLeft(columns[1], indent & row.winner, style(small, gold))
    page.writeLeft(columns[2], indent & row.club, style(small, silver))

func divisionColumns(area: Area; game: Game; country: Country): seq[Area] =
  ## One for the time, and one for each division of a country.
  var weights = @[yearWeight]
  for _ in game.leagues[country].divisions: weights.add divisionWeight
  area.columns(weights)

func addDivisionNames(page: var Page; game: Game; country: Country; line: Area) =
  ## The heads of these columns.
  for i, division in game.leagues[country].divisions:
    page.addTextBox(line.divisionColumns(game, country)[i + 1],
                    game.competitions[division].shortName, style(tiny, silver), box(gray))

func addPastDivisions(page: var Page; game: Game; years: seq[AnnualAwards]; pages: Pages;
                      country: Country; view: range[pastManagers .. pastTopScorers]) =
  ## Who won in each division in each season.
  let lines = listArea.inside(listMargin).rows(seasonsPerPage + 1)
  page.addDivisionNames(game, country, lines[0])
  page.addSeasons(game, pages, lines[1 .. ^1].mapIt(it.divisionColumns(game, country)[0]))
  for row, awards in years.given(pages):
    let columns = lines[row + 1].divisionColumns(game, country)
    for i, division in awards.countries[country].divisions:
      let winner = if view == pastManagers: division.manager else: division.topScorer
      let start = if view == pastManagers: "" else: $division.goals & "/"
      page.writeCentered(columns[i + 1], [start & winner.secondName & "/" &
        game.clubs[winner.club].englishShortName], style(tiny, gold))

func countPages*(game: Game; view: AwardsView): int =
  ## How many pages a view has.
  if view == thisSeason: 1 else: game.countSeasonPages

func annualAwardsPage*(lettering: Lettering; game: Game; years: seq[AnnualAwards]; pages: Pages;
                       country: Country; view: AwardsView; next: Option[Country]): Page =
  ## A view of the awards of a country; `years` begin with this season and go back.
  result = newPage(lettering, awardsPhoto)
  result.addTitle(tr("{country} Annual Awards", country = country.adjective),
                  game.competitions[game.leagues[country].divisions[0]].colors)
  result.addToday(game)
  if view != thisSeason: result.addShade(listArea)
  case view
  of thisSeason: result.addThisSeason(game, years[0], country)
  of pastManagers, pastTopScorers: result.addPastDivisions(game, years, pages, country, view)
  of pastEuropean .. pastToYoungPlayers, pastFairPlay:
    result.addPastPlayers(game, years, pages, country, view)
  result.addViewButtons(view)
  var (buttons, weights) = countryBar(next)
  if pages.count > 1:
    buttons = @[previousButton(laterSeasons), buttons[0], nextButton(earlierSeasons)] &
      buttons[1 .. ^1]
    weights = bottomWithPages[0 .. buttons.high]
  result.addBar(bottomBar, buttons, weights)
  result.letTurnTabs(AwardsView.mapIt(ord(it)), ord(view), pages, laterSeasons, earlierSeasons)

# --- Monthly awards ---
# The managers of the month of a season.

const
  firstWinnerTarget = 10
  mostDivisions = 4 ## of a country
  seasonMonths = [8, 9, 10, 11, 12, 1, 2, 3, 4, 5, 6] ## of a season
  monthsArea = area(20, 120, 601, 301)

func addWinner(page: var Page; game: Game; award: PastMonthlyAward; column: Area; number: int;
               isLatest: bool) =
  let manager = game.findManager(award)
  if manager.isSome: page.targets.add Target(number: number, area: column, manager: manager)
  page.writeCentered(column, [award.secondName & "/" & game.clubs[award.club].englishShortName],
                     style(tiny, if isLatest: lightCyan else: silver))

func addMonths(page: var Page; game: Game; season: SeasonMonths; country: Country) =
  ## A row for each month, with a column for each division.
  let lines = monthsArea.inside(listMargin).rows(seasonMonths.len + 1)
  page.addDivisionNames(game, country, lines[0])
  for i, month in seasonMonths:
    let columns = lines[i + 1].divisionColumns(game, country)
    let year = season.season + (if month < seasonMonths[0]: 1 else: 0)
    page.addNumber(columns[0], shortenMonth(month, year))
    for division, award in season.awards[month][country]:
      if award.isSome:
        page.addWinner(game, award.get, columns[division + 1],
                       firstWinnerTarget + mostDivisions * (i + 1) + division,
                       isLatest = month == game.today.get.month and season.season == game.season)

func monthlyAwardsPage*(lettering: Lettering; game: Game; season: SeasonMonths; country: Country;
                        next: Option[Country]; hasOthers = false): Page =
  ## The best managers of each month in the divisions of a country, with buttons to other seasons if
  ## there are some.
  result = newPage(lettering, managersPhoto)
  result.addTitle(tr"Managers Of The Month",
                  game.competitions[game.leagues[country].divisions[0]].colors)
  result.addSubtitle(tr("Season {season}", season = describeSeason(season.season)))
  result.addToday(game)
  result.addShade(monthsArea)
  result.addMonths(game, season, country)
  var (buttons, weights) = countryBar(next)
  if hasOthers:
    buttons = @[barButton(some(earlierSeasons), @(tr"Previous Season".splitRows), tiny), buttons[0],
                barButton(some(laterSeasons), @(tr"Next Season".splitRows), tiny)] &
      buttons[1 .. ^1]
    weights = bottomWithPages[0 .. buttons.high]
  result.addBar(bottomBar, buttons, weights)
  result.letTurn(earlierSeasons, laterSeasons)
