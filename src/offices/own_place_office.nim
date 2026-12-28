## The places in the UEFA Cup, and what they come from, straight from the world.

import std/math
import ../mode/european_places as european_places_mode
import ../sim/games
import ../world/worlds

type OwnPlaceOffice = ref object of PlaceOffice
  world: World

const noRank = 100 ## of a country that may send nobody

proc newPlaceOffice*(world: World): PlaceOffice = OwnPlaceOffice(world: world)

func readRanking*(world: World): seq[EuropeanCountry] =
  ## The countries with places in this season, the best first.
  result = @[]
  for i, ranked in world.europeanRanking:
    result.add EuropeanCountry(country: ranked.country, places: ranked.places, rank: i + 1,
                               points: world.clubAnnals[ranked.country].europeanPoints.sum)

method readGame(office: OwnPlaceOffice): Game = office.world.game

method readRandom(office: OwnPlaceOffice): Random = office.world.random

method storeRandom(office: OwnPlaceOffice; random: Random) = office.world.random = random

method takeCountries(office: OwnPlaceOffice): seq[EuropeanCountry] =
  let world = office.world
  world.europeanRanking.setLen(0)
  result = @[]
  for id, club in world.game.clubs:
    if club.continent == some(europe):
      result.add EuropeanCountry(country: id, points: world.clubAnnals[id].europeanPoints.sum)

method storePlaces(office: OwnPlaceOffice; country: EuropeanCountry) =
  ## They come in the order of their ranks.
  office.world.europeanRanking.add RankedCountry(country: country.country, places: country.places)

method readPlaces(office: OwnPlaceOffice; country: ClubId): EuropeanCountry =
  for i, ranked in office.world.europeanRanking:
    if ranked.country == country:
      return EuropeanCountry(country: country, places: ranked.places, rank: i + 1)
  EuropeanCountry(country: country, rank: noRank)

method readRecord(office: OwnPlaceOffice; team: ClubId): EuropeanRecord =
  template seasons: untyped = office.world.clubAnnals[team].europeanSeasons
  result = default(EuropeanRecord)
  for year, sum in result.mpairs:
    sum = YearAbroad(points: seasons[year].points, matches: seasons[year].matches)
