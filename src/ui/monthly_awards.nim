## The managers of the month of a season.

import std/options
import ../sim/games
import ../sim/competitions/awards
import awards as annual_awards, bars, languages, months, page

const
  managersPhoto = Photo(file: "bobby.pcx")
  firstWinnerTarget = 10
  mostDivisions = 4 ## of a country
  seasonMonths = [8, 9, 10, 11, 12, 1, 2, 3, 4, 5, 6] ## of a season
  listArea = area(20, 120, 601, 301)
  listMargin = 2

func yearOf(game: Game; month: int): int = game.season + (if month < seasonMonths[0]: 1 else: 0)

func addWinner(page: var Page; game: Game; award: MonthlyAward; column: Area; number: int;
               isLatest: bool) =
  page.targets.add Target(number: number, area: column, manager: some(award.manager))
  page.writeCentered(column, [game.managers[award.manager].secondName & "/" &
                              game.clubs[award.club].englishShortName],
                     style(tiny, if isLatest: lightCyan else: silver))

func monthlyAwardsPage*(lettering: Lettering; game: Game; awards: MonthlyAwards; country: Country;
                        next: Option[Country]): Page =
  ## The best managers of each month in the divisions of a country.
  result = newPage(lettering, managersPhoto)
  result.addTitle(tr"Managers Of The Month",
                  game.competitions[game.leagues[country].divisions[0]].colors)
  result.addSubtitle(tr("Season {season}", season = describeSeason(game.season)))
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  result.addShade(listArea)
  let lines = listArea.inside(listMargin).rows(seasonMonths.len + 1)
  result.addDivisionNames(game, country, lines[0])
  for i, month in seasonMonths:
    let columns = lines[i + 1].divisionColumns(game, country)
    result.addButton(columns[0], [shortenMonth(month, game.yearOf(month))], none(int),
                     style(small, cyan), box(darkBlue))
    for division, award in awards[month][country]:
      if award.isSome:
        result.addWinner(game, award.get, columns[division + 1],
                         firstWinnerTarget + mostDivisions * (i + 1) + division,
                         isLatest = month == game.today.get.month)
  let (buttons, weights) = countryBar(next)
  result.addBar(bottomBar, buttons, weights)
