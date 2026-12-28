## How good the clubs of each country were in the cups of Europe in the last years. That decides how
## many of them may take part.

import ../[games, lists, teams]

const yearsCounted* = 6 ## the season that is over, and those before

type
  EuropeanSeason* = object
    ## What a club has done there in a season.
    matches*: int ## 0 if it did not take part
    points*: int
  History*[T] = array[yearsCounted, T] ## the latest season first

func rateCountry*(seasons: openArray[EuropeanSeason]): int =
  ## A thousand times the points that its clubs got on average, without those who stayed at home.
  var count = 0
  result = 0
  for season in seasons:
    if season.matches != 0:
      result += season.points
      inc count
  if count > 0: result = result * 1000 div count

func rateCountries*(game: Game; latest: List[ClubId, EuropeanSeason]):
    seq[tuple[country: ClubId, rating: int]] =
  ## The same for each country of Europe, by the season of every club.
  result = @[]
  for country in game.clubs.ids:
    if not game.isNational(country) or game.clubs[country].continent != some(europe): continue
    var seasons: seq[EuropeanSeason]
    for club, season in latest:
      if not game.isNational(club) and game.clubs[club].nation == some(country):
        seasons.add season
    result.add (country, seasons.rateCountry)

func followedBy*[T](history: History[T]; latest: T): History[T] =
  ## The same with one season more. The oldest is forgotten.
  result[0] = latest
  for year in 1 ..< yearsCounted: result[year] = history[year - 1]
