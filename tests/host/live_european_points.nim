## What clubs and countries do in Europe while the original runs, and how a season of it ends.

import original_saves/[european_points_reader, game_reader, original_memory]
import sim/[european_points, games]
export european_points_reader

const
  ratingsAt = 0x81'u32 ## of a country, a number for each season

proc writeSeasons(memory: OriginalMemory; club: ClubId; seasons: History[EuropeanSeason]) =
  let start = club.placeOf.address
  for year, season in seasons:
    memory.write(start + pointsAt + uint32(year), int8(season.points))
    memory.write(start + matchesAt + uint32(year), int8(season.matches))

proc notePoints*(memory: OriginalMemory; club: ClubId; points: int) =
  ## Count a match in Europe for this season.
  var seasons = memory.readSeasons(club)
  inc seasons[0].matches
  seasons[0].points += points
  memory.writeSeasons(club, seasons)

proc addRating(memory: OriginalMemory; country: ClubId; rating: int) =
  let start = country.placeOf.address + ratingsAt
  var ratings: History[int32]
  for year, old in ratings.mpairs: old = memory.read(start + uint32(4 * year), int32)
  for year, rating in ratings.followedBy(int32(rating)):
    memory.write(start + uint32(4 * year), rating)

proc closeEuropeanSeason*(memory: OriginalMemory; game: Game) =
  ## Rate the countries of Europe by the season that is over, and begin a new one.
  var latest: List[ClubId, EuropeanSeason]
  for club in game.clubs.ids: latest.add memory.readSeasons(club)[0]
  for (country, rating) in game.rateCountries(latest): memory.addRating(country, rating)
  for club in game.clubs.ids:
    memory.writeSeasons(club, memory.readSeasons(club).followedBy(EuropeanSeason()))
