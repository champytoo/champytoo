## The years from one World Cup to the next. What national teams play depends on them.

import ../named_values

type FourYears* = enum
  ## A season, by what there is in it.
  afterWorldCup ## the first half of the qualifiers for the European Championship
  withEuropeanChampionship
  afterEuropeanChampionship ## the first half of the qualifiers for the World Cup
  withWorldCup

const firstAfterWorldCup = 1994

func inFourYears*(season: int): FourYears =
  ## What there is in a season, given by the year in which it begins.
  afterWorldCup.turned(season - firstAfterWorldCup)
