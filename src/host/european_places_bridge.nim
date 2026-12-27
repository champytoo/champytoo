## The places in the UEFA Cup, in the original's memory and in the place of the original's rules.

import std/options
import ../mode/european_places as european_places_mode
import ../sim/[european_places, games, random]
import ../ui/display
import computer, guest_memory, live_game, live_random, processor, stand_ins

type OriginalPlaceOffice = ref object of PlaceOffice
  computer: Computer

const
  sharePlacesAt* = 0x333F4'u32
  pointsAt = 0x85'u32 ## in a country, for each of five years
  years = 5
  (placesAt, rankAt) = (0xA4'u32, 0xA5'u32)
  noRank = 100'i8

func readCountries*(memory: GuestMemory; game: Game): seq[EuropeanCountry] =
  ## The countries of Europe, in the order of the original's list.
  for id, club in game.clubs:
    if club.continent != some(europe): continue
    let start = id.placeOf.address
    var country = EuropeanCountry(country: id, places: int(memory.read(start + placesAt, int8)),
                                  rank: int(memory.read(start + rankAt, int8)))
    for year in 0 ..< years:
      country.points += int(memory.read(start + pointsAt + uint32(4 * year), int32))
    result.add country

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

proc shareEuropeanPlaces*(computer: Computer; display: Display) =
  ## Take over from now on.
  let office = OriginalPlaceOffice(computer: computer)
  computer.standInFor(sharePlacesAt, proc (computer: Computer; registers: Registers): int32 =
    office.sharePlaces(display))
