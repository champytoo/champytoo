## The awards of the seasons: those of this one, and who won each of them before.

import std/[options, sequtils, strutils]
import ../sim/[awards, games]
import bars, months, names, page

type
  AwardsView* = enum
    ## What the page can show, in the order of its buttons.
    thisSeason, pastEuropean, pastByWriters, pastByPlayers, pastToYoungPlayers, pastManagers,
    pastTopScorers, pastFairPlay
  AwardRow = object
    ## An award of this season with its winner.
    award, winner, club: string

const
  countryAdjectives*: array[Country, string] = [
    "English", "Scottish", "German", "French", "Italian", "Spanish", "Dutch", "Belgian",
    "Portuguese"]
  nextCountryTarget* = 8
  awardsPhoto = Photo(file: "trophy2.pcx")
  viewButtons: array[AwardsView, array[2, string]] = [
    ["This Year's", "Awards"], ["Past European", "Awards"], ["Past Football", "Writers' Awards"],
    ["Past PFA", "Awards"], ["Past PFA Young", "Player Awards"], ["Past Manager", "Awards"],
    ["Past Top", "Goalscorers"], ["Past Fair", "Play Awards"]]
  buttonBars = [(area: area(10, 65, 621, 31), views: thisSeason .. pastByPlayers),
                (area: area(10, 414, 621, 31), views: pastToYoungPlayers .. pastFairPlay)]
  bottomWeights = [4, 1]
  listArea = area(20, 99, 601, 312)
  listMargin = 2
  thisSeasonWeights = [2, 1, 1]
  thisSeasonRows = 15
  pastWeights = [1, 4, 5]
  yearWeight = 4 ## of the seasons, next to
  divisionWeight = 9
  indent = "  "
  european = "European Footballer Of The Year"
  fairPlay = "FA Fair Play Award"
  playerAwards: array[PlayerAward, string] = [
    "Football Writers' Footballer Of The Year", "PFA Player Of The Year",
    "PFA Young Player Of The Year"]

func countryBar*(next: Option[Country]): tuple[buttons: seq[BarButton], weights: seq[int]] =
  ## The buttons at the bottom: to leave, and to see the next country if there is one.
  result.buttons.add doneButton
  if next.isSome:
    result.buttons.add barButton(some(nextCountryTarget),
                                 @[countryAdjectives[next.get], "League"], tiny)
    result.weights = @bottomWeights

func addViewButtons(page: var Page; shown: AwardsView) =
  for bar in buttonBars:
    var buttons: seq[BarButton]
    for view in bar.views:
      let isShown = view == shown
      buttons.add barButton(some(ord(view)), @(viewButtons[view]), tiny,
                            color = if isShown: softYellow else: silver,
                            background = if isShown: darkGray else: gray)
    page.addBar(bar.area, buttons)

func describe(game: Game; award: string; winner: Winner): AwardRow =
  AwardRow(award: award, winner: winner.fullName,
           club: game.clubs[winner.club].englishShortName)

func listAwards(game: Game; awards: AnnualAwards; country: Country): seq[AwardRow] =
  ## All awards of a season.
  template divisions: untyped = game.leagues[country].divisions
  let ours = awards.countries[country]
  result.add game.describe(european, awards.european)
  for award, winner in ours.players: result.add game.describe(playerAwards[award], winner)
  for i, division in ours.divisions:
    result.add game.describe(game.competitions[divisions[i]].name & " Manager Of The Year",
                             division.manager)
  for i, division in ours.divisions:
    var row = game.describe(game.competitions[divisions[i]].name & " Top Goalscorer",
                            division.topScorer)
    row.winner = align($division.goals, 2) & " - " & row.winner
    result.add row
  result.add AwardRow(award: fairPlay, winner: game.clubs[ours.fairPlay].englishLongName)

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

func addSeasons(page: var Page; game: Game; places: seq[Area]) =
  ## The names of the seasons, back to the first one of the game.
  for yearsAgo, place in places:
    let season = game.season - yearsAgo
    let name = if season >= game.firstSeason: describeSeason(season) else: ""
    page.addButton(place, [name], none(int), style(small, cyan), box(darkBlue))

iterator given(game: Game; years: seq[AnnualAwards]): (int, AnnualAwards) =
  ## The awards of each season that has some, and how many years ago that was.
  for yearsAgo, awards in years:
    if awards.isGiven and game.season - yearsAgo >= game.firstSeason: yield (yearsAgo, awards)

func addPastPlayers(page: var Page; game: Game; years: seq[AnnualAwards]; country: Country;
                    view: range[pastEuropean .. pastFairPlay]) =
  ## Who won one award in each season.
  let rows = listArea.inside(listMargin).rows(years.len)
  page.addSeasons(game, rows.mapIt(it.columns(pastWeights)[0]))
  for yearsAgo, awards in game.given(years):
    let columns = rows[yearsAgo].columns(pastWeights)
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

func divisionColumns*(area: Area; game: Game; country: Country): seq[Area] =
  ## One for the time, and one for each division of a country.
  var weights = @[yearWeight]
  for _ in game.leagues[country].divisions: weights.add divisionWeight
  area.columns(weights)

func addDivisionNames*(page: var Page; game: Game; country: Country; line: Area) =
  ## The heads of these columns.
  for i, division in game.leagues[country].divisions:
    page.addButton(line.divisionColumns(game, country)[i + 1],
                   [game.competitions[division].shortName], none(int), style(tiny, silver),
                   box(gray))

func addPastDivisions(page: var Page; game: Game; years: seq[AnnualAwards]; country: Country;
                      view: range[pastManagers .. pastTopScorers]) =
  ## Who won in each division in each season.
  let lines = listArea.inside(listMargin).rows(years.len + 1)
  page.addDivisionNames(game, country, lines[0])
  page.addSeasons(game, lines[1 .. ^1].mapIt(it.divisionColumns(game, country)[0]))
  for yearsAgo, awards in game.given(years):
    let columns = lines[yearsAgo + 1].divisionColumns(game, country)
    for i, division in awards.countries[country].divisions:
      let winner = if view == pastManagers: division.manager else: division.topScorer
      let start = if view == pastManagers: "" else: $division.goals & "/"
      page.writeCentered(columns[i + 1], [start & winner.secondName & "/" &
        game.clubs[winner.club].englishShortName], style(tiny, gold))

func annualAwardsPage*(lettering: Lettering; game: Game; years: seq[AnnualAwards];
                       country: Country; view: AwardsView; next: Option[Country]): Page =
  ## A view of the awards of a country; `years` begin with this season and go back.
  result = newPage(lettering, awardsPhoto)
  result.addTitle(countryAdjectives[country] & " Annual Awards",
                  game.competitions[game.leagues[country].divisions[0]].colors)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if view != thisSeason: result.addShade(listArea)
  case view
  of thisSeason: result.addThisSeason(game, years[0], country)
  of pastManagers, pastTopScorers: result.addPastDivisions(game, years, country, view)
  of pastEuropean .. pastToYoungPlayers, pastFairPlay:
    result.addPastPlayers(game, years, country, view)
  result.addViewButtons(view)
  let (buttons, weights) = countryBar(next)
  result.addBar(bottomBar, buttons, weights)
