## What clubs and countries do in Europe while the original runs, and how a season of it ends.

import original_saves/[european_points_reader, game_reader, original_memory]
import sim/[european_points, games]
export european_points_reader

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
