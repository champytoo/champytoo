## How good the clubs of each country were in the cups of Europe in the last years. That decides how
## many of them may take part.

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
  for season in seasons:
    if season.matches != 0:
      result += season.points
      inc count
  if count > 0: result = result * 1000 div count

func followedBy*[T](history: History[T]; latest: T): History[T] =
  ## The same with one season more. The oldest is forgotten.
  result[0] = latest
  for year in 1 ..< yearsCounted: result[year] = history[year - 1]
