## What clubs and countries have done in Europe, in the memory of the original.

import std/algorithm
import ../sim/games
import ../sim/competitions/[european_places, european_points]
import game_reader, original_memory

const
  pointsAt* = 0x75'u32 ## of a club, a byte for each season
  matchesAt* = 0x7B'u32 ## the same
  olderRatingsAt = 0x85'u32 ## from the second one on, which places in the UEFA Cup are for
  yearsForPlaces = 5
  (placesAt, rankAt) = (0xA4'u32, 0xA5'u32)

func readCountries*(memory: OriginalMemory; game: Game): seq[EuropeanCountry] =
  ## The countries of Europe, in the order of the original's list.
  result = @[]
  for id, club in game.clubs:
    if club.continent != some(europe): continue
    let start = id.placeOf.address
    var country = EuropeanCountry(country: id, places: int(memory.read(start + placesAt, int8)),
                                  rank: int(memory.read(start + rankAt, int8)))
    for year in 0 ..< yearsForPlaces:
      country.points += int(memory.read(start + olderRatingsAt + uint32(4 * year), int32))
    result.add country

func readRanking*(memory: OriginalMemory; game: Game): seq[EuropeanCountry] =
  ## Those with places in the UEFA Cup, the best first.
  for country in memory.readCountries(game):
    if country.places > 0: result.add country
  result.sort(proc (one, other: EuropeanCountry): int = cmp(one.rank, other.rank))

func readSeasons*(memory: OriginalMemory; club: ClubId): History[EuropeanSeason] =
  let start = club.placeOf.address
  result = default(History[EuropeanSeason])
  for year, season in result.mpairs:
    season.points = int(memory.read(start + pointsAt + uint32(year), int8))
    season.matches = int(memory.read(start + matchesAt + uint32(year), int8))
