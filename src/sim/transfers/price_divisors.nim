## How dear football is in each country.

import ../games

const divisors = [(england, 1.0), (spain, 1.0), (portugal, 2.1), (france, 1.7), (italy, 1.2),
                  (germany, 2.0), (belgium, 2.0), (netherlands, 2.0), (scotland, 1.5)]

func priceDivisor*(game: Game; country: Option[ClubId]): float =
  ## By how much everything is cheaper in a country than where football is richest.
  const dearest = 10
  if country.isNone: return float(dearest)
  for (league, divisor) in divisors:
    if country == some(game.leagues[league].nations[0]): return divisor
  template team: untyped = game.clubs[country.get]
  float(dearest - team.reputation div (2 * max(1, team.developed)))
