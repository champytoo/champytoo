## The three databases that the game comes with: its teams, players and managers.

import std/[options, parseutils, strutils, tables]
import ../sim/entries except Table
import ../sim/games
import databases

const
  formations = ["VDEF", "532VD", "SWPVD", "442D", "451D", "CNTN", "532N", "352SW", "352N", "AJAX",
    "442N", "CMSN", "DIAN", "433N", "532A", "442A", "433VA", "424VA", "VATT"]
  styles = {"CONT": 1, "PASS": 1, "DRCT": 2, "LONG": 3}.toTable
  colors = {"BLA": 128, "WHI": 129, "DWHI": 130, "VLRED": 133, "LRED": 134, "RED": 135, "DRED": 136,
    "VDRED": 137, "VLORA": 138, "LORA": 139, "ORA": 140, "DORA": 141, "VDORA": 142, "VLYEL": 143,
    "LYEL": 144, "YEL": 145, "DYEL": 146, "VDYEL": 147, "VLGRN": 148, "LGRN": 149, "GRN": 150,
    "DGRN": 151, "DGRE": 151, "VDGRN": 152, "VLBLU": 153, "LBLU": 154, "BLU": 155, "DBLU": 156,
    "VDBLU": 157, "VLPUR": 158, "LPUR": 159, "PUR": 160, "DPUR": 180, "VDPUR": 162, "VLGRY": 163,
    "LGRY": 164, "GRY": 165, "DGRY": 166, "VDGRY": 167, "VLCYA": 168, "LCYA": 169, "CYA": 170,
    "DCYA": 171, "VDCYA": 172, "VLTRQ": 173, "LTRQ": 174, "TRQ": 175, "DTRQ": 176, "VDTRQ": 177,
    "VLWIN": 178, "LWIN": 179, "WIN": 180, "DWIN": 181, "VDWIN": 182, "LTUR": 174}.toTable
  continents: array[Continent, string] = ["AFRICA", "ASIA", "CONCACAF", "EUROPE", "OCEANIA",
    "SOUTH AMERICA", "EXTINCT"]
  regions = ["ASIA", "BALKAN", "BRAZIL", "GREAT BRITAIN", "CARIBBEAN", "CENTRAL AFRICA",
    "CENTRAL AMERICA", "EASTERN EUROPE", "FRANCE", "GERMANY", "ITALY", "LOW COUNTRIES",
    "MIDDLE EAST", "NORTH AFRICA", "NORTH AMERICA", "NORTHERN EUROPE", "OCEANIA", "RUSSIA",
    "SCANDINAVIA", "SOUTH AFRICA", "SOUTH AMERICA", "SOUTHERN EUROPE", "SPAIN"]
  olderRegions = {"BRITAIN": "GREAT BRITAIN", "SCANDANAVIA": "SCANDINAVIA"}.toTable
    ## as they are written in the databases for 1996/97
  unknown = -1
  byteValues = 256
  positionFields: array[Position, string] = ["Goalkeeper", "Sweeper", "Defence", "Anchor",
    "Midfield", "Support", "Attack"]
  sideFields: array[Side, string] = ["Right Sided", "Left Sided", "Central"]
  attributeFields: array[Attribute, string] = ["Aggression", "Big-Occasion", "Character",
    "Consistency", "Creativity", "Determination", "Dirtyness", "Dribbling", "Flair", "Heading",
    "Influence", "Inj Prone", "Adaptability", "Off the ball", "Pace", "Passing", "Positioning",
    "Set Pieces", "Shooting", "Stamina", "Strength", "Tackling", "Technique"]
  firstYear = 1900
  (thisYear, olderYear) = (1997, 1994)
    ## in which the ages in the database are right, or most of those in one for 1996/97

func leadingNumber(text: string): int = discard text.parseInt(result)
  ## The number that a text begins with, or 0.

func partsOf(date: string; mostParts: int): seq[int] =
  ## The numbers of a date, which are divided by points or strokes.
  let divider = if '.' in date: '.' else: '/'
  result = @[]
  for part in date.split(divider, maxsplit = mostParts - 1): result.add part.leadingNumber

func toDate*(text: string): Option[Date] =
  ## A date such as `13.8.70`, or none if it makes no sense.
  let parts = text.partsOf(3)
  if parts.len == 3 and parts[0] in 1 .. 31 and parts[1] in 1 .. 12 and parts[2] in 0 .. 81:
    some(Date(day: parts[0], month: parts[1], year: firstYear + parts[2]))
  else: none(Date)

func toMonth(text: string): Option[Month] =
  ## A month such as `7.96`. The years before 10 are those of the next century.
  let parts = text.partsOf(2)
  if parts.len == 2 and parts[1] >= 0 and parts[0] in 1 .. 12:
    let century = if parts[1] < 10: firstYear + 100 else: firstYear
    some(Month(month: parts[0], year: century + parts[1]))
  else: none(Month)

func value(database: Database; row: int; field: string): int =
  database.number(row, field).get(unknown)

func color(database: Database; row: int; field: string): int =
  colors.getOrDefault(database.text(row, field), unknown)

func readHome(team: var Club; database: Database; row: int) =
  ## What part of the world a country is in. Its continent stands where clubs have their country.
  let place = database.text(row, "Nation").toUpperAscii
  for continent, name in continents:
    if place == name: team.continent = some(continent)
  if team.continent.isNone: return
  let region = database.text(row, "Region").toUpperAscii
  team.region = regions.find(olderRegions.getOrDefault(region, region))
  team.developed = database.value(row, "Developed")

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
  team.europeanPoints = read("TCoef 89-93") div 5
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
  team.isUnder21 = read("Under 21") != 0
  team.isReserveTeam = read("B team ?") != 0
  team.transferRecord = float(read("Transfer Record"))

func readTeams*(database: Database): seq[TeamEntry] =
  ## All clubs and countries of `TMDATA.DB1`.
  result = @[]
  for row in 0 ..< database.len:
    var entry = TeamEntry(country: database.text(row, "Nation"),
                          division: database.text(row, "Division"),
                          lastDivision: database.text(row, "Last Division"))
    entry.team.readNames(database, row)
    entry.team.readHome(database, row)
    entry.team.readTeam(database, row)
    result.add entry

func readBirth(database: Database; row: int): Date =
  ## If only the age is known, then only the year.
  let age = database.value(row, "Age")
  database.text(row, "Date of Birth").toDate.get(
    Date(year: if age == 0: firstYear
               elif database.isOlder: olderYear - age
               else: thisYear - age))

func readPlayer(player: var Player; database: Database; row: int) =
  template read(field: string): int = database.value(row, field)
  player.firstName = database.text(row, "First Name")
  player.secondName = database.text(row, "Second Name")
  player.caps = read("Caps")
  player.goals = read("Goals")
  player.born = database.readBirth(row)
  for position, fit in player.positions.mpairs: fit = Fit(read(positionFields[position]) and 3)
  for side, fit in player.sides.mpairs: fit = Fit(read(sideFields[side]) and 3)
  player.ability = read("Ability")
  player.potential = read("Potential")
  player.reputation = read("Reputation")
  for attribute, value in player.attributes.mpairs:
    value = read(attributeFields[attribute])
    if value > int8.high: value -= byteValues # a few that are below 0 lost their sign

func readPlayers*(database: Database): seq[PlayerEntry] =
  ## All of `PLAYERS.DB1`.
  result = @[]
  for row in 0 ..< database.len:
    var entry = PlayerEntry(country: database.text(row, "Nation"),
                            club: database.text(row, "Current Club"),
                            joined: database.text(row, "Date Joined").toMonth,
                            contractEnds: database.text(row, "Contract Ends").toMonth)
    entry.player.readPlayer(database, row)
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

func readManagers*(database: Database): seq[ManagerEntry] =
  ## All of `MGDATA.DB1`.
  result = @[]
  for row in 0 ..< database.len:
    var entry = ManagerEntry(country: database.text(row, "Nation"),
                             favoriteClub: database.text(row, "Favoured Club"),
                             club: database.text(row, "Current Club"),
                             nationalTeam: database.text(row, "National Job"),
                             joinedClub: database.text(row, "Date Joined").toMonth,
                             joinedNationalTeam: database.text(row, "Date Started").toMonth,
                             confidence: 100 * database.value(row, "Board Conf."),
                             isPlaying: database.value(row, "Playing ?") != 0)
    entry.manager.readManager(database, row)
    result.add entry
