## How well clubs and countries have done against those of other countries, which decides who is
## seeded.

const
  yearsOfClubs = 5
  yearsOfCountries = 3

type
  YearAbroad* = object
    points*, matches*: int
  EuropeanRecord* = array[1 .. yearsOfClubs, YearAbroad] ## the last year first
  RecordSum = object
    thousandths, matches: int

func add(sum: var RecordSum; year: YearAbroad) =
  const thousand = 1000
  sum.thousandths += year.points * thousand
  sum.matches += year.matches

func average(sum: RecordSum): int = (if sum.matches == 0: 0 else: sum.thousandths div sum.matches)
  ## Thousandths of a point for each match.

func rateCountry*(record: EuropeanRecord; standing: int): int =
  ## How good a national team is. If it has not played much, its players count too.
  const enough = 30
  var sum: RecordSum
  for year in 1 .. yearsOfCountries: sum.add record[year]
  if sum.matches >= enough: return sum.average
  ((enough - sum.matches) * standing * 10 + sum.average * sum.matches) div enough

func rateClub*(own: EuropeanRecord; ofCountry: openArray[EuropeanRecord];
               yearsPlayed, standing: int): int =
  ## How good a club is: as good as all of its country, or better. For the years before the game
  ## its `standing` has to do.
  const (matchesBefore, worth) = (10, 100)
  var mine, ours: RecordSum
  for record in ofCountry:
    for year in 1 .. yearsOfClubs:
      if year <= yearsPlayed: ours.add record[year]
      else:
        ours.matches += matchesBefore
        ours.thousandths += standing * worth
  for year in 1 .. min(yearsPlayed, yearsOfClubs): mine.add own[year]
  max(ours.average, mine.average)
