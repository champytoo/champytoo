## Which teams of the database come into a new game, and how they are in it.

import std/[options, sequtils]
import ../[games, name_book, random, teams]
import entries

const
  homes*: array[Country, string] = ["England", "Scotland", "Germany", "France", "Italy", "Spain",
    "Holland", "Belgium", "Portugal"] ## as the database calls them
  lowerDivisions: array[Country, seq[string]] = [@["ED1", "ED2", "ED3"], @["SD1", "SD2", "SD3"],
    @["GD2", "GNL"], @["FD2"], @["ISB", "ISC"], @["SP2", "SPN"], @["HD2"], @["BD2"],
    @["PD2", "PNL"]] ## by their codes
  passing = 1 ## a style of play
  purePassing = 0
    ## Nobody can choose it, and no rule knows it. The original meant it for clubs from Spain and
    ## France, but gives it to all that pass.
  unknownClub* = "Minor Team" ## stands for each club that is not in the game
  standIns = [unknownClub, "Retired", "Non League", "Free Transfer", "Schoolboy"]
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

func indexCountries*(entries: seq[TeamEntry]): NameIndex =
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
  if result.continent.isNone and result.style == passing: result.style = purePassing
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
