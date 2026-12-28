## Share the places in the UEFA Cup among the countries when a season begins.

import ../sim/[european_places, european_records, games, random, teams]
import ../ui/display
export european_places, european_records

type PlaceOffice* = ref object of RootObj
  ## Where the places are kept. `src/offices/` keeps them; in the tests the original can.

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody keeps the places")

method readGame*(office: PlaceOffice): Game {.base, gcsafe.} = fail()

method readRandom*(office: PlaceOffice): Random {.base, gcsafe.} =
  ## Where chance is.
  fail()

method storeRandom*(office: PlaceOffice; random: Random) {.base, gcsafe.} = fail()

method takeCountries*(office: PlaceOffice): seq[EuropeanCountry] {.base, gcsafe.} =
  ## The countries of Europe with their points; the places of all are taken away.
  fail()

method storePlaces*(office: PlaceOffice; country: EuropeanCountry) {.base, gcsafe.} = fail()

method readPlaces*(office: PlaceOffice; country: ClubId): EuropeanCountry {.base, gcsafe.} =
  ## The places of a country in this season, and its rank. One that may send nobody has a rank below
  ## all others.
  fail()

method readRecord*(office: PlaceOffice; team: ClubId): EuropeanRecord {.base, gcsafe.} =
  ## How a team has done against those of other countries.
  fail()

func fairPlayNews(game: Game; country: ClubId): Message =
  Message(team: country, title: "Fair Play Award",
          text: "An extra place in this season's UEFA Cup has been awarded to " &
            game.clubs[country].englishLongName &
            " as a result of winning last season's Fair Play award.")

proc sharePlaces*(office: PlaceOffice; display: Display) =
  ## Give each country its places, and tell the player if one more goes to a country that is
  ## played.
  let game = office.readGame
  var given = 0
  for ranked in office.takeCountries.rankCountries:
    var country = ranked
    var random = office.readRandom
    if game.winsFairPlay(country, given, random):
      inc country.places
      inc given
      office.storeRandom(random)
      if game.isPlayed(country.country): display.tell(game.fairPlayNews(country.country))
    else: office.storeRandom(random)
    office.storePlaces(country)
