## How many clubs of each country of Europe may play in the UEFA Cup.
##
## The countries go in the order of the points that their clubs have won in five years. Three more
## places are for countries whose clubs play fair.

import std/options
import ../[games, random, swap_sorting]

type EuropeanCountry* = object
  country*: ClubId
  points*: int ## thousandths, of the last five years
  places*: int
  rank*: int ## from 1

const
  mostCountries = 48 ## that may send anybody
  fairPlayPlaces = 3
  placesUpTo = [(3, 4), (8, 3), (21, 2)] ## the last rank with so many places; all others have one
  fairestIn97 = ["England", "Norway", "Sweden"] ## as it was in the real seasons
  fairestIn98 = ["England", "Norway", "Finland"]

func placesOfRank(rank: int): int =
  for (last, places) in placesUpTo:
    if rank <= last: return places
  1

func rankCountries*(countries: openArray[EuropeanCountry]): seq[EuropeanCountry] =
  ## The best country first, with the places that its clubs have earned. The weakest ones
  ## get none.
  result = @countries
  result.sortBySwapping(proc (one, other: EuropeanCountry): bool = one.points > other.points)
  if result.len > mostCountries: result.setLen(mostCountries)
  for i, country in result.mpairs:
    country.rank = i + 1
    country.places = placesOfRank(country.rank)

func oddsOfFairPlay(region: int): int =
  ## In how many years a country of a part of Europe is among the fairest once.
  case region
  of 3, 15: 5 # Britain and the Alps
  of 9, 18, 19: 50 # Germany and the north
  else: 16

func winsFairPlay*(game: Game; country: EuropeanCountry; given: int; random: var Random): bool =
  ## Does the country get one more place, if so many were given before? The last countries get what
  ## is left.
  const firstByChance = 1999
  if given == fairPlayPlaces: return false
  template team: untyped = game.clubs[country.country]
  let year = game.today.get.year
  case year
  of 1997: team.englishShortName in fairestIn97
  of 1998: team.englishShortName in fairestIn98
  elif year >= firstByChance:
    random.isOneIn(team.region.oddsOfFairPlay) or
      country.rank + fairPlayPlaces - given > mostCountries
  else: false
