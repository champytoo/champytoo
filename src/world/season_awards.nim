## The awards of each season, as the pages about them want them.

import std/sequtils
import worlds

func listSeasonAwards*(world: World): seq[AnnualAwards] =
  ## Those of this season and of the ones before, the latest first; a season without awards has an
  ## empty place for each of them.
  var nothing: AnnualAwards
  for country, league in world.game.leagues:
    if league.isPlayed: nothing.countries[country].divisions.setLen(league.divisions.len)
  result = @[]
  for yearsAgo in 0 ..< shownSeasons:
    var awards = nothing
    for given in world.trophies.seasons:
      if given.season == some(world.game.season - yearsAgo): awards = given
    result.add awards

func forgetOldAwards*(world: World) =
  ## At the end of a season, keep only the awards that will still be shown in the next one.
  let first = world.game.season + 2 - shownSeasons
  world.trophies.seasons.keepItIf(it.season.isSome and it.season.get >= first)
