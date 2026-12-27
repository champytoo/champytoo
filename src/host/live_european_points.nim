## What clubs and countries have done in Europe, in the memory of the original.

import std/algorithm
import ../sim/[european_places, european_points, games, teams]
import guest_memory, live_game

const
  pointsAt = 0x75'u32 ## of a club, a byte for each season
  matchesAt = 0x7B'u32 ## the same
  ratingsAt = 0x81'u32 ## of a country, a number for each season
  olderRatingsAt = 0x85'u32 ## from the second one on, which places in the UEFA Cup are for
  yearsForPlaces = 5
  (placesAt, rankAt) = (0xA4'u32, 0xA5'u32)

func readCountries*(memory: GuestMemory; game: Game): seq[EuropeanCountry] =
  ## The countries of Europe, in the order of the original's list.
  for id, club in game.clubs:
    if club.continent != some(europe): continue
    let start = id.placeOf.address
    var country = EuropeanCountry(country: id, places: int(memory.read(start + placesAt, int8)),
                                  rank: int(memory.read(start + rankAt, int8)))
    for year in 0 ..< yearsForPlaces:
      country.points += int(memory.read(start + olderRatingsAt + uint32(4 * year), int32))
    result.add country

func readRanking*(memory: GuestMemory; game: Game): seq[EuropeanCountry] =
  ## Those with places in the UEFA Cup, the best first.
  for country in memory.readCountries(game):
    if country.places > 0: result.add country
  result.sort(proc (one, other: EuropeanCountry): int = cmp(one.rank, other.rank))

func readSeasons*(memory: GuestMemory; club: ClubId): History[EuropeanSeason] =
  let start = club.placeOf.address
  for year, season in result.mpairs:
    season.points = int(memory.read(start + pointsAt + uint32(year), int8))
    season.matches = int(memory.read(start + matchesAt + uint32(year), int8))

proc writeSeasons(memory: GuestMemory; club: ClubId; seasons: History[EuropeanSeason]) =
  let start = club.placeOf.address
  for year, season in seasons:
    memory.write(start + pointsAt + uint32(year), int8(season.points))
    memory.write(start + matchesAt + uint32(year), int8(season.matches))

proc notePoints*(memory: GuestMemory; club: ClubId; points: int) =
  ## Count a match in Europe for this season.
  var seasons = memory.readSeasons(club)
  inc seasons[0].matches
  seasons[0].points += points
  memory.writeSeasons(club, seasons)

proc addRating(memory: GuestMemory; country: ClubId; rating: int) =
  let start = country.placeOf.address + ratingsAt
  var ratings: History[int32]
  for year, old in ratings.mpairs: old = memory.read(start + uint32(4 * year), int32)
  for year, rating in ratings.followedBy(int32(rating)):
    memory.write(start + uint32(4 * year), rating)

proc closeEuropeanSeason*(memory: GuestMemory; game: Game) =
  ## Rate the countries of Europe by the season that is over, and begin a new one.
  for country in game.clubs.ids:
    if not game.isNational(country) or game.clubs[country].continent != some(europe): continue
    var latest: seq[EuropeanSeason]
    for club in game.clubs.ids:
      if not game.isNational(club) and game.clubs[club].nation == some(country):
        latest.add memory.readSeasons(club)[0]
    memory.addRating(country, latest.rateCountry)
  for club in game.clubs.ids:
    memory.writeSeasons(club, memory.readSeasons(club).followedBy(EuropeanSeason()))
