## The places in the UEFA Cup, and what they come from, in the original's memory.

import mode/european_places as european_places_mode
import original_saves/[european_points_reader, game_reader, original_memory]
import sim/[european_places, games, random]
import computer, live_random

type OriginalPlaceOffice* = ref object of PlaceOffice
  computer: Computer

const
  (placesAt, rankAt) = (0xA4'u32, 0xA5'u32)
  noRank = 100'i8
  (yearPointsAt, yearMatchesAt) = (0x75'u32, 0x7B'u32) ## in a team, for each year from 1 on

method readGame(office: OriginalPlaceOffice): Game = office.computer.memory.readGame

method readRandom(office: OriginalPlaceOffice): Random = office.computer.memory.readRandom

method storeRandom(office: OriginalPlaceOffice; random: Random) =
  office.computer.memory.writeRandom(random)

method takeCountries(office: OriginalPlaceOffice): seq[EuropeanCountry] =
  let memory = office.computer.memory
  result = memory.readCountries(memory.readGame)
  for number in 0 ..< memory.countClubs:
    let start = ClubId(number).placeOf.address
    memory.write(start + placesAt, 0'i8)
    memory.write(start + rankAt, noRank)

method storePlaces(office: OriginalPlaceOffice; country: EuropeanCountry) =
  let start = country.country.placeOf.address
  office.computer.memory.write(start + placesAt, int8(country.places))
  office.computer.memory.write(start + rankAt, int8(country.rank))

method readPlaces(office: OriginalPlaceOffice; country: ClubId): EuropeanCountry =
  let start = country.placeOf.address
  let memory = office.computer.memory
  EuropeanCountry(country: country, places: int(memory.read(start + placesAt, int8)),
                  rank: int(memory.read(start + rankAt, int8)))

method readRecord(office: OriginalPlaceOffice; team: ClubId): EuropeanRecord =
  let start = team.placeOf.address
  result = default(EuropeanRecord)
  for year, sum in result.mpairs:
    sum.points = int(office.computer.memory.read(start + yearPointsAt + uint32(year), int8))
    sum.matches = int(office.computer.memory.read(start + yearMatchesAt + uint32(year), int8))

proc newPlaceOffice*(computer: Computer): PlaceOffice = OriginalPlaceOffice(computer: computer)
