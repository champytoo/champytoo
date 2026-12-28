## Which teams of the database come into a new game, and how they are in it.

import std/options
import entries, games, name_book, random, teams

const
  mostTeams* = 2300
  homes: array[Country, string] = ["England", "Scotland", "Germany", "France", "Italy", "Spain",
    "Holland", "Belgium", "Portugal"] ## as the database calls them
  lowerDivisions: array[Country, seq[string]] = [@["ED1", "ED2", "ED3"], @["SD1", "SD2", "SD3"],
    @["GD2", "GNL"], @["FD2"], @["ISB", "ISC"], @["SP2", "SPN"], @["HD2"], @["BD2"],
    @["PD2", "PNL"]] ## by their codes
  passing = 1 ## a style of play
  purePassing = 0
    ## Nobody can choose it, and no rule knows it. The original meant it for clubs from Spain and
    ## France, but gives it to all that pass.

type IntakeRound = enum
  ## The database is gone through until there are enough teams.
  thoseNeeded, someByLuck, allOthers

func isNeeded(entry: TeamEntry; leagues: set[Country]): bool =
  ## Is it in every game with these leagues? All countries are.
  if entry.isEssential or entry.team.continent.isSome: return true
  for country in leagues:
    if entry.country == homes[country]: return true
  false

func chooseTeams*(entries: seq[TeamEntry]; leagues: set[Country]; random: var Random): seq[int] =
  ## The places in the database of those that come into the game, in its order.
  var isChosen = newSeq[bool](entries.len)
  var count = 0
  for round in IntakeRound:
    for place, entry in entries:
      if count == mostTeams: break
      let isLucky = round != thoseNeeded and random.isOneIn(3)
      let isWanted = case round
        of thoseNeeded: entry.isNeeded(leagues)
        of someByLuck: isLucky
        of allOthers: true
      if isWanted and not isChosen[place]:
        isChosen[place] = true
        inc count
  result = @[]
  for place, isIn in isChosen:
    if isIn: result.add place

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
  result.cash = result.cash * game.priceLevel
  result.transferRecord = result.transferRecord * game.priceLevel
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
