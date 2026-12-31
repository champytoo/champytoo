## The three databases that the game comes with: its teams, players and managers.

import std/[math, options, parseutils, strutils, tables]
import ../sim/games
import bytes, databases
import ../sim/start/entries except Table

const
  colors = colorWords.toTable
  styles = styleWords.toTable
  olderRegions = {"BRITAIN": "Great Britain", "SCANDANAVIA": "Scandinavia"}.toTable
    ## as they are written in the databases before 1997/98
  richRegions = ["Great Britain", "France", "Germany", "Italy", "Low Countries",
    "Northern Europe", "Scandinavia", "Spain", "North America", "Oceania"]
  poorRegions = ["Balkan", "Russia", "Central Africa", "North Africa", "South Africa"]
  unknown = -1
  byteValues = 256
  positionFields: array[Position, string] = ["Goalkeeper", "Sweeper", "Defence", "Anchor",
    "Midfield", "Support", "Attack"]
  sideFields: array[Side, string] = ["Right Sided", "Left Sided", "Central"]
  attributeFields: array[Attribute, string] = ["Aggression", "Big-Occasion", "Character",
    "Consistency", "Creativity", "Determination", "Dirtyness", "Dribbling", "Flair", "Heading",
    "Influence", "Inj Prone", "Adaptability", "Off the ball", "Pace", "Passing", "Positioning",
    "Set Pieces", "Shooting", "Stamina", "Strength", "Tackling", "Technique"]
  century = 100
  mostInDate = 9999 ## A larger number is no part of a date.
  olderYear = 1994 ## in which most of the ages are right in a database from before 1997/98
  youngestAge = 16 ## Who is younger is in no database.
  longestContract = 12 ## No contract ends later than so many years after the first season begins.

func leadingNumber(text: string): int =
  ## The number that a text begins with, or 0. One that is too large is not known.
  try: discard text.parseInt(result)
  except ValueError: result = unknown
  if result > mostInDate: result = unknown

func partsOf(date: string; mostParts: int): seq[int] =
  ## The numbers of a date, which are divided by points or strokes.
  let divider = if '.' in date: '.' else: '/'
  result = @[]
  for part in date.split(divider, maxsplit = mostParts - 1): result.add part.leadingNumber

func toYear(lastDigits, latest: int): int =
  ## The year with these last two digits that is not after the latest one.
  latest - floorMod(latest - lastDigits, century)

func toDate*(text: string; season = usualSeason): Option[Date] =
  ## The day when somebody was born, such as `13.8.70`, or none if it makes no sense.
  let parts = text.partsOf(3)
  if parts.len != 3 or parts[0] notin 1 .. 31 or parts[1] notin 1 .. 12 or
      parts[2] notin 0 ..< century: return none(Date)
  let year = parts[2].toYear(latest = season.inFiles - youngestAge)
  if year < firstYear: none(Date)
  else: some(Date(day: parts[0], month: parts[1], year: year + season.yearsAdded))

func toMonth*(text: string; season = usualSeason): Option[Month] =
  ## A month such as `7.96`. In the files of 1997/98, the years before 10 are those of the next
  ## century.
  let parts = text.partsOf(2)
  if parts.len != 2 or parts[1] < 0 or parts[0] notin 1 .. 12: return none(Month)
  let year = if parts[1] < century: parts[1].toYear(latest = season.inFiles + longestContract)
             else: firstYear + parts[1]
  some(Month(month: parts[0], year: year + season.yearsAdded))

func value(database: Database; row: int; field: string): int =
  database.number(row, field).get(unknown)

func color(database: Database; row: int; field: string): int =
  colors.getOrDefault(database.text(row, field), unknown)

func guessDevelopment*(team: Club): int =
  ## How developed a country is, from 1 to 3, if nothing says it. The databases and saved games of
  ## 1995/96 do not.
  let region = if team.region < 0: "" else: regions[team.region]
  if team.isInEuropeanUnion or region in richRegions: 1
  elif region in poorRegions: 3
  else: 2

func readHome(team: var Club; database: Database; row: int) =
  ## What part of the world a country is in. Its continent stands where clubs have their country.
  let place = continents.findWord(database.text(row, "Nation"))
  if place < 0: return
  team.continent = some(Continent(place))
  let region = database.text(row, "Region")
  team.region = regions.findWord(olderRegions.getOrDefault(region.toUpperAscii, region))
  team.developed = if database.has("Developed"): database.value(row, "Developed")
                   else: team.guessDevelopment

func readNames(team: var Club; database: Database; row: int) =
  ## All that has no name of its own is called by the long name of the team.
  let name = database.text(row, "UK Long Name")
  func orName(text: string): string = (if text == "": name else: text)
  (team.longName, team.englishLongName) = (name, name)
  team.shortName = database.text(row, "UK Short Name").orName
  team.englishShortName = team.shortName
  team.nationality = database.text(row, "UK description").orName
  team.town = database.text(row, "City or Area").orName
  team.ground = database.text(row, "Stadium Name").orName

func readTeam(team: var Club; database: Database; row: int) =
  template read(field: string): int = database.value(row, field)
  team.x = read("X Co-ord")
  team.y = read("Y Co-ord")
  team.isInEuropeanUnion = read("EEC Member") != 0
  team.europeanPoints = read("TCoef 89-93") div 5 # the field has the sum of five seasons
  team.capacity = read("Capacity")
  team.seats = read("Seating")
  team.following = read("Following")
  team.reputation = read("Reputation")
  team.blend = read("Blend")
  team.formation = formations.find(database.text(row, "Formation"))
  team.style = styles.getOrDefault(database.text(row, "Style"), unknown)
  team.homeColors = Colors(text: database.color(row, "Home Text Col"),
                           background: database.color(row, "Home Back Col"))
  team.awayColors = Colors(text: database.color(row, "Away Text Col"),
                           background: database.color(row, "Away Back Col"))
  team.lastPosition = read("Last Position")
  team.cash = 1000 * float(read("Cash"))
  team.leagueStandard = read("League Std")
  team.isUnder21 = read("Under 21") > 0 ## not if it says nothing
  team.isReserveTeam = read("B team ?") > 0
  team.transferRecord = float(read("Transfer Record"))

func guessSeason*(players: Database): int =
  ## In which year a season begins by a database: when most players have joined their clubs. It is
  ## the usual one if they do not say that, or if it makes no sense. An older file only fits one.
  result = players.findOlderYear.get(usualSeason.first)
  if players.isOlder: return
  var joined: CountTable[int]
  for row in 0 ..< players.len:
    let parts = players.text(row, "Date Joined").partsOf(2)
    if parts.len == 2 and parts[1] in 0 ..< century: joined.inc parts[1]
  if joined.len == 0: return
  let year = joined.largest.key.toYear(latest = possibleSeasons.b)
  if year in usualSeason.first .. possibleSeasons.b: result = year

func readTeams*(database: Database): seq[TeamEntry] =
  ## All clubs and countries of `TMDATA.DB1`.
  result = newSeqOfCap[TeamEntry](database.len) # as they take much room
  for row in 0 ..< database.len:
    var entry = TeamEntry(country: database.text(row, "Nation"),
                          division: database.text(row, "Division"),
                          lastDivision: database.text(row, "Last Division"))
    entry.team.readNames(database, row)
    entry.team.readTeam(database, row)
    entry.team.readHome(database, row)
    result.add entry

func readBirth(database: Database; row: int; season: DatabaseSeason): Date =
  ## If only the age is known, then only the year.
  let age = database.value(row, "Age")
  database.text(row, "Date of Birth").toDate(season).get(
    Date(year: if age == 0: firstYear
               elif database.isOlder: olderYear - age
               else: season.first - age))

func readPlayer(player: var Player; database: Database; row: int; season: DatabaseSeason) =
  template read(field: string): int = database.value(row, field)
  player.firstName = database.text(row, "First Name")
  player.secondName = database.text(row, "Second Name")
  player.caps = read("Caps")
  player.goals = read("Goals")
  player.born = database.readBirth(row, season)
  for position, fit in player.positions.mpairs: fit = Fit(read(positionFields[position]) and 3)
  for side, fit in player.sides.mpairs: fit = Fit(read(sideFields[side]) and 3)
  player.ability = read("Ability")
  player.potential = read("Potential")
  player.reputation = read("Reputation")
  for attribute, value in player.attributes.mpairs:
    value = read(attributeFields[attribute])
    if value > int8.high: value -= byteValues # a few that are below 0 lost their sign

func readPlayers*(database: Database; season = usualSeason): seq[PlayerEntry] =
  ## All of `PLAYERS.DB1`.
  result = newSeqOfCap[PlayerEntry](database.len) # as they take much room
  for row in 0 ..< database.len:
    var entry = PlayerEntry(country: database.text(row, "Nation"),
                            club: database.text(row, "Current Club"),
                            joined: database.text(row, "Date Joined").toMonth(season),
                            contractEnds: database.text(row, "Contract Ends").toMonth(season))
    entry.player.readPlayer(database, row, season)
    result.add entry

func readManager(manager: var Manager; database: Database; row: int) =
  template read(field: string): int = database.value(row, field)
  manager.firstName = database.text(row, "First Name")
  manager.secondName = database.text(row, "Second Name")
  manager.yearsInGame = read("Yrs In Game")
  manager.motivation = read("Motivating Abil")
  manager.judgement = read("Judgement")
  manager.reputation = read("Reputation")
  manager.formation = formations.find(database.text(row, "Formation"))
  manager.style = styles.getOrDefault(database.text(row, "Style"), unknown)

func readManagers*(database: Database; season = usualSeason): seq[ManagerEntry] =
  ## All of `MGDATA.DB1`.
  result = @[]
  for row in 0 ..< database.len:
    var entry = ManagerEntry(country: database.text(row, "Nation"),
                             favoriteClub: database.text(row, "Favoured Club"),
                             club: database.text(row, "Current Club"),
                             nationalTeam: database.text(row, "National Job"),
                             joinedClub: database.text(row, "Date Joined").toMonth(season),
                             joinedNationalTeam: database.text(row, "Date Started").toMonth(season),
                             confidence: 100 * database.value(row, "Board Conf."),
                             isPlaying: database.value(row, "Playing ?") != 0)
    entry.manager.readManager(database, row)
    result.add entry
