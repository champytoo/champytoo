## Which teams of the database come into a new game, and what is wrong with a database.

import std/[algorithm, options, sequtils]
import ../[games, name_book, random, teams]
import ../competitions/[european_cups, famous_competitions]
import ../countries/[qualifiers_1997, tournaments]
import entries

# --- Team intake ---
# Which teams of the database come into a new game, and how they are in it.

const
  homes*: array[Country, string] = ["England", "Scotland", "Germany", "France", "Italy", "Spain",
    "Holland", "Belgium", "Portugal"] ## as the database calls them
  lowerDivisions: array[Country, seq[string]] = [@["ED1", "ED2", "ED3"], @["SD1", "SD2", "SD3"],
    @["GD2", "GNL"], @["FD2"], @["ISB", "ISC"], @["SP2", "SPN"], @["HD2"], @["BD2"],
    @["PD2", "PNL"]] ## by their codes
  unknownClub* = "Minor Team" ## stands for each club that is not in the game
  standIns* = [unknownClub, "Retired", "Non League", "Free Transfer", "Schoolboy"]
    ## These are no real clubs, and may be from nowhere.
  luckyRounds = 2
  otherNames = {"Holland": @["Netherlands"], "Bielorussia": @["Belarus"],
                "Czech Republic": @["Czechia", "Czechoslovakia"],
                "USA": @["United States"],
                "Eire": @["Republic Of Ireland", "Ireland"],
                "Republic Of Ireland": @["Eire", "Ireland"]}
    ## What other databases may call a country that the rules know by a name.

func addOtherNames*(book: var NameBook) =
  ## Let the rules find each country that has another name in this database.
  let countries = book.index(nations)
  for (name, others) in otherNames:
    if countries.findTeam(name).isSome: continue
    for other in others:
      let country = countries.findTeam(other)
      if country.isNone: continue
      book.note SharedName(text: name, holder: nations, owner: int(country.get))
      break

func indexCountries(entries: seq[TeamEntry]): NameIndex =
  ## The countries of a database, for finding them by any of their names.
  var book = NameBook()
  for place, entry in entries:
    if entry.team.continent.isNone: continue
    for name in [entry.team.longName, entry.team.shortName]:
      discard book.share(name, nations, place)
  book.addOtherNames
  book.index(nations)

func withStandIns*(entries: seq[TeamEntry]): seq[TeamEntry] =
  ## Add the clubs that are none, as far as a database is without them.
  result = entries
  for name in standIns:
    if entries.anyIt(it.team.longName == name): continue
    result.add TeamEntry(team: Club(
      longName: name, shortName: name, englishLongName: name, englishShortName: name,
      nationality: name, town: name, ground: name, reputation: 1, formation: -1, style: -1))

func withoutStrangers*(entries: seq[TeamEntry]): seq[TeamEntry] =
  ## Leave out the clubs of countries that the database does not have.
  let countries = entries.indexCountries
  entries.filterIt(it.team.continent.isSome or it.team.longName in standIns or
                   countries.findTeam(it.country).isSome)

func drawForNothing*(entries: seq[TeamEntry]; random: var Random) =
  ## The original only had room for so many teams, and drew who comes in. All did, and they do here
  ## however many there are, but the luck of the game goes on from there.
  for _ in 1 .. luckyRounds * entries.len: discard random.isOneIn(3)

func shareNames(book: var NameBook; team: var Club; id: ClubId) =
  ## Write all its names into the book.
  template share(name: untyped; holder: NameHolder) =
    name = book.share(name, holder, int(id))
  let holder = if team.continent.isSome: nations else: clubs
  share team.longName, holder
  share team.shortName, holder
  share team.englishLongName, holder
  share team.englishShortName, holder
  share team.nationality, places
  share team.town, places
  share team.ground, places

func findCompetition(index: NameIndex; code: string): Option[CompetitionId] =
  let number = index.find(code)
  if number.isSome: some(CompetitionId(number.get)) else: none(CompetitionId)

func takeIn*(entry: TeamEntry; id: ClubId; game: Game; divisions: NameIndex;
             book: var NameBook): Club =
  ## The team as it comes into the game, but for the country and the reserves of a club: those can
  ## only be found when all teams have a name.
  result = entry.team
  book.shareNames(result, id)
  if result.continent.isNone and result.style == passingStyle:
    result.style = purePassing # the original meant this for clubs from Spain and France
  result.division = divisions.findCompetition(entry.division)
  result.lastDivision = divisions.findCompetition(entry.lastDivision)
  for country, codes in lowerDivisions:
    if not game.leagues[country].isPlayed and entry.lastDivision in codes: result.lastPosition = 0

func findReserves*(game: Game; club: Club; clubsByName: NameIndex): Option[ClubId] =
  ## The second team of a club, which has its name with a `B` or a 2.
  if club.isReserveTeam or club.isNational: return none(ClubId)
  for ending in [" B", " 2"]:
    for name in [club.englishLongName, club.englishShortName]:
      let found = clubsByName.findTeam(name & ending)
      if found.isSome and game.clubs[found.get].isReserveTeam: return found
  none(ClubId)

# --- Database faults ---
# What is wrong with a database, so that no game could be made from it, or none with some leagues.

type
  FaultKind* = enum
    unreadableFile, lacksCountry, wrongClubCount
  DatabaseFault* = object
    kind*: FaultKind
    name*: string ## of the file, of the country, or the code of a division
    reason*: string ## why a file cannot be read
    clubs*, neededClubs*: int ## of a division

const divisionSizes: array[Country, seq[tuple[division: FamousCompetition; clubs: int]]] = [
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
  result = @homes & @southAmericans & @[turkey, japan]
  for table in tablesOf1997: result.add table.mapIt(it.country)
  for guests in worldCupPlan.guests: result.add guests.of1998 & guests.of2002
  for isWorldCup in [true, false]: result.add listPlannedHosts(isWorldCup)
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
  for country in leagues:
    let home = countries.findTeam(homes[country])
    if home.isNone: continue
    for (division, needed) in divisionSizes[country]:
      let code = competitionMarks[division]
      let count = entries.countClubs(countries, home, code)
      if count != needed:
        result.add DatabaseFault(kind: wrongClubCount, name: code, clubs: count,
                                 neededClubs: needed)

# --- Moved clubs ---
# Databases of others often have the divisions of another season, whose sizes the rules do not know.
# Then clubs move up or down until the sizes fit.

type MovedClub* = object
  ## A club that is in another division now.
  entry*: int ## its place in the database
  before*, after*: string ## the codes of the divisions

const outsideDivisions: array[Country, string] = ["ENL", "SNL", "GNL", "FNL", "ISC", "SPN", "HNL",
  "BNL", "PNL"] ## where the clubs are below the divisions of the game

func listClubs(entries: seq[TeamEntry]; countries: NameIndex; country: Country):
    seq[seq[int]] =
  ## The clubs of each division of a country, the best first, and then those of no division. Of
  ## those, only first teams can come up.
  let home = countries.findTeam(homes[country])
  let codes = divisionSizes[country].mapIt(competitionMarks[it.division])
  result = newSeq[seq[int]](codes.len + 1)
  if home.isNone: return
  for place, entry in entries:
    if entry.team.continent.isSome or entry.team.longName in standIns or
        countries.findTeam(entry.country) != home: continue
    let division = codes.find(entry.division)
    if division >= 0: result[division].add place
    elif not (entry.team.isReserveTeam or entry.team.isUnder21): result[^1].add place
  for clubs in result.mitems:
    clubs.sort(proc (one, other: int): int =
      cmp(entries[other].team.reputation, entries[one].team.reputation))

func canBeFilled(clubs: seq[seq[int]]; needed: seq[int]): bool =
  ## Are there enough clubs, and are most of the right ones in each division already?
  let enough = clubs.mapIt(it.len).foldl(a + b) >= needed.foldl(a + b)
  enough and toSeq(needed.pairs).allIt(2 * clubs[it[0]].len >= it[1])

func countPlayers(entries: seq[TeamEntry]; clubsOfPlayers: seq[string]): seq[int] =
  ## How many of the players each team has.
  var book = NameBook()
  for place, entry in entries:
    template team: untyped = entry.team
    if team.continent.isSome: continue
    for name in [team.longName, team.shortName, team.englishLongName, team.englishShortName]:
      discard book.share(name, clubs, place)
  let index = book.index(clubs)
  result = newSeq[int](entries.len)
  for name in clubsOfPlayers:
    let club = index.findTeam(name)
    if club.isSome: inc result[int(club.get)]

func listLeagues*(entries: seq[TeamEntry]; clubsOfPlayers: seq[string]): set[Country] =
  ## The countries whose leagues a database has. The older ones only have some: elsewhere clubs are
  ## missing, or most of those in a division have no players. If a league only has some clubs too
  ## few or too many, it is one of them, and `findFaults` tells about it.
  result = {}
  let (countries, players) = (entries.indexCountries, entries.countPlayers(clubsOfPlayers))
  for country, divisions in divisionSizes:
    let clubs = entries.listClubs(countries, country)
    if not clubs.canBeFilled(divisions.mapIt(it.clubs)): continue
    if clubs[0 ..< divisions.len].allIt(2 * it.countIt(players[it] > 0) >= it.len):
      result.incl country

func moveClubs*(entries: var seq[TeamEntry]): seq[MovedClub] =
  ## Let each division have as many clubs as the rules need, and tell which ones have moved. The
  ## worst of a division go down, and the best of the next one come up. A country stays as it is if
  ## its divisions are not even half full.
  result = @[]
  let countries = entries.indexCountries
  for country, divisions in divisionSizes:
    var clubs = entries.listClubs(countries, country)
    let needed = divisions.mapIt(it.clubs)
    if not clubs.canBeFilled(needed): continue
    for i, size in needed:
      while clubs[i].len > size: clubs[i + 1].insert(clubs[i].pop, 0)
      for lower in i + 1 .. clubs.high:
        while clubs[i].len < size and clubs[lower].len > 0:
          clubs[i].add clubs[lower][0]
          clubs[lower].delete(0)
    let codes = divisions.mapIt(competitionMarks[it.division]) & outsideDivisions[country]
    for i, code in codes:
      for place in clubs[i]:
        let before = entries[place].division
        if before == code or i == divisions.len and before notin codes: continue
        result.add MovedClub(entry: place, before: before, after: code)
        entries[place].division = code
