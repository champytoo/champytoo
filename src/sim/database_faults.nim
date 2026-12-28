## What is wrong with a database, so that no game could be made from it, or none with some leagues.

import std/[options, sequtils]
import entries, european_cups, famous_competitions, games, name_book, qualifiers_1997, team_intake,
    tournaments

type
  FaultKind* = enum
    unreadableFile, lacksCountry, lacksUnknownClub, wrongClubCount
  DatabaseFault* = object
    kind*: FaultKind
    name*: string ## of the file, of the country, or the code of a division
    reason*: string ## why a file cannot be read
    clubs*, neededClubs*: int ## of a division

const divisionSizes: array[Country, seq[tuple[division: FamousCompetition, clubs: int]]] = [
  @[(englishPremier, 20), (englishFirst, 24), (englishSecond, 24), (englishThird, 24)],
  @[(scottishPremier, 10), (scottishFirst, 10), (scottishSecond, 10), (scottishThird, 10)],
  @[(germanFirst, 18), (germanSecond, 18)], @[(frenchFirst, 18), (frenchSecond, 22)],
  @[(italianFirst, 18), (italianSecond, 20)], @[(spanishFirst, 20), (spanishSecond, 22)],
  @[(dutchFirst, 18), (dutchSecond, 18)], @[(belgianFirst, 18), (belgianSecond, 18)],
  @[(portugueseFirst, 18), (portugueseSecond, 18)]]
  ## The cups count on these too, as each round has its number of clubs.

func listNeededCountries(): seq[string] =
  ## Those that the rules know by name. They have leagues, or play for the World Cup of 1998 or in
  ## it, or hold a tournament later.
  const (worldCups, championships) = (@[2002, 2006, 2010, 2014, 2018, 2022, 2026],
                                      @[2004, 2008, 2012, 2016, 2020, 2024])
  result = @homes & @southAmericans & @[turkey, japan]
  for table in tablesOf1997: result.add table.mapIt(it.country)
  for guests in worldCupPlan.guests: result.add guests.of1998 & guests.of2002
  result.add worldCups.mapIt(hostOf(it, isWorldCup = true)) &
    championships.mapIt(hostOf(it, isWorldCup = false))
  result = result.deduplicate

func countClubs(entries: seq[TeamEntry]; countries: NameIndex; home: Option[ClubId];
                code: string): int =
  ## How many clubs of a country play in a division.
  result = 0
  for entry in entries:
    if entry.team.continent.isNone and entry.division == code and
        countries.findTeam(entry.country) == home: inc result

func findFaults*(entries: seq[TeamEntry]; leagues: set[Country]): seq[DatabaseFault] =
  ## Why the teams of a database are not enough for a game with these leagues.
  result = @[]
  let countries = entries.indexCountries
  for name in listNeededCountries():
    if countries.findTeam(name).isNone:
      result.add DatabaseFault(kind: lacksCountry, name: name)
  if not entries.hasUnknownClub: result.add DatabaseFault(kind: lacksUnknownClub)
  for country in leagues:
    let home = countries.findTeam(homes[country])
    if home.isNone: continue
    for (division, needed) in divisionSizes[country]:
      let code = competitionMarks[division]
      let count = entries.countClubs(countries, home, code)
      if count != needed:
        result.add DatabaseFault(kind: wrongClubCount, name: code, clubs: count,
                                 neededClubs: needed)
