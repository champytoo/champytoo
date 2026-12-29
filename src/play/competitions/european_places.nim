## Who of a country comes into the cups of Europe, and how many places each country gets.

import std/math
import ../../sim/[games, teams]
import ../../sim/competitions/[european_cups, official_competitions]
import ../../ui/[display, languages]
import ../../world/worlds
import organizer

export european_cups, official_competitions

# --- Chosen entrants ---
# Letting chance and strength decide who of a country comes into a competition.

proc chooseEntrant*(organizer: Organizer; search: EntrantSearch): Option[ClubId] =
  ## One of the best clubs that is free. All clubs have to be known as they are now.
  result = organizer.game.findEntrant(search, organizer.random)

proc chooseFromBelow*(organizer: Organizer; nation: ClubId;
                      below, competition: CompetitionId; luck = 0): ClubId =
  ## The same for a competition of a country that needs a club from below its divisions.
  organizer.chooseEntrant(EntrantSearch(nation: nation, below: some(below), luck: luck,
                                        taken: organizer.entrantsOf(competition))).get

# --- European places ---
# The places in the UEFA Cup: how many each country gets when a season begins, and what they come
# from.

const noRank = 100 ## of a country that may send nobody

func readRanking*(world: World): seq[EuropeanCountry] =
  ## The countries with places in this season, the best first.
  result = @[]
  for i, ranked in world.europeanRanking:
    result.add EuropeanCountry(country: ranked.country, places: ranked.places, rank: i + 1,
                               points: world.clubAnnals[ranked.country].europeanPoints.sum)

func readPlaces*(world: World; country: ClubId): EuropeanCountry =
  ## The places of a country in this season, and its rank. One that may send nobody has a rank below
  ## all others.
  for i, ranked in world.europeanRanking:
    if ranked.country == country:
      return EuropeanCountry(country: country, places: ranked.places, rank: i + 1)
  EuropeanCountry(country: country, rank: noRank)

func readRecord*(world: World; team: ClubId): EuropeanRecord =
  ## How a team has done against those of other countries.
  template seasons: untyped = world.clubAnnals[team].europeanSeasons
  result = default(EuropeanRecord)
  for year, sum in result.mpairs:
    sum = YearAbroad(points: seasons[year].points, matches: seasons[year].matches)

func fairPlayNews(game: Game; country: ClubId): Message =
  Message(team: country, title: tr"Fair Play Award",
          text: tr("An extra place in this season's UEFA Cup has been awarded to {country} as a " &
                   "result of winning last season's Fair Play award.",
                   country = game.clubs[country].englishLongName))

func listCountries(world: World): seq[EuropeanCountry] =
  ## The countries of Europe with their points. Nobody has a place yet.
  result = @[]
  for id, club in world.game.clubs:
    if club.continent == some(europe):
      result.add EuropeanCountry(country: id, points: world.clubAnnals[id].europeanPoints.sum)

proc sharePlaces*(world: World; display: Display) =
  ## Give each country its places, and tell the player if one more goes to a country that is
  ## played.
  template game: untyped = world.game
  world.europeanRanking.setLen(0)
  var given = 0
  for ranked in world.listCountries.rankCountries:
    var country = ranked
    if game.winsFairPlay(country, given, world.random):
      inc country.places
      inc given
      if game.isPlayed(country.country): display.tell(game.fairPlayNews(country.country))
    world.europeanRanking.add RankedCountry(country: country.country, places: country.places)
