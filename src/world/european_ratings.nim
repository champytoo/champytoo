## How good the clubs of each country are in Europe, season after season.

import worlds

func closeEuropeanSeason*(world: World) =
  ## Rate the countries of Europe by the season that is over, and begin a new one.
  template game: untyped = world.game
  var latest: List[ClubId, EuropeanSeason]
  for annals in world.clubAnnals.items: latest.add annals.europeanSeasons[0]
  for (country, rating) in game.rateCountries(latest):
    var history: History[int]
    history[0] = game.clubs[country].europeanPoints
    for year in 1 .. pointYears: history[year] = world.clubAnnals[country].europeanPoints[year]
    history = history.followedBy(rating)
    game.clubs[country].europeanPoints = history[0]
    for year in 1 .. pointYears: world.clubAnnals[country].europeanPoints[year] = history[year]
  for annals in world.clubAnnals.items.mitems:
    annals.europeanSeasons = annals.europeanSeasons.followedBy(EuropeanSeason())
