## Lists of teams in two columns, such as the seeds of a competition.

import std/options
import ../sim/games
import ../sim/competitions/[competition_past, european_places]
import day_fixtures, languages, list_pages, months, page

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
