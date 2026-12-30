## The countries and clubs of the invented game.

import std/options
import database_files, made_up_names
import sim/random
import sim/competitions/famous_competitions

# --- World map ---
# The countries of the invented game, and how their leagues are made up. The countries are the
# real ones, as ChampyToo asks for them by name; how good they are is made up.

type
  CountryNames* = object
    name*, shortName*, nationality*: string
    region*: string
    isInUnion*: bool ## the European one, in 1997
  LeagueShape* = object
    ## How many clubs a division has.
    code*: string
    clubs*: int
    hasMatches*: bool ## Clubs that play below the divisions of the game have none.
  Leagues* = object
    country*: string
    divisions*: seq[LeagueShape] ## from the best one down

func land(name, nationality, region: string; isInUnion = false; shortName = ""): CountryNames =
  CountryNames(name: name, shortName: if shortName == "": name else: shortName,
               nationality: nationality, region: region, isInUnion: isInUnion)

func shape(division: FamousCompetition; clubs: int): LeagueShape =
  LeagueShape(code: competitionMarks[division], clubs: clubs, hasMatches: true)

func lower(code: string): LeagueShape = LeagueShape(code: code, clubs: 40)
  ## Enough clubs to fill up the cup of a country.

func leagues(country: string; divisions: varargs[LeagueShape]): Leagues =
  Leagues(country: country, divisions: @divisions)

const
  britain = "GREAT BRITAIN"
  scandinavia = "SCANDINAVIA"
  north = "NORTHERN EUROPE"
  east = "EASTERN EUROPE"
  balkan = "BALKAN"
  south = "SOUTHERN EUROPE"
  german = "GERMANY"
  lowCountries = "LOW COUNTRIES"
  russian = "RUSSIA"

  ofEurope* = @[
    land("England", "English", britain, true), land("Scotland", "Scottish", britain, true),
    land("Wales", "Welsh", britain, true),
    land("Northern Ireland", "Northern Irish", britain, true),
    land("Republic Of Ireland", "Irish", britain, true, shortName = "Eire"),
    land("Germany", "German", german, true), land("Austria", "Austrian", german, true),
    land("Switzerland", "Swiss", german), land("Liechtenstein", "Liechtensteiner", german),
    land("France", "French", "FRANCE", true), land("Italy", "Italian", "ITALY", true),
    land("San Marino", "Sammarinese", "ITALY"), land("Spain", "Spanish", "SPAIN", true),
    land("Portugal", "Portuguese", "SPAIN", true), land("Holland", "Dutch", lowCountries, true),
    land("Belgium", "Belgian", lowCountries, true),
    land("Luxembourg", "Luxembourger", lowCountries, true),
    land("Denmark", "Danish", scandinavia, true), land("Sweden", "Swedish", scandinavia, true),
    land("Norway", "Norwegian", scandinavia), land("Finland", "Finnish", scandinavia, true),
    land("Iceland", "Icelandic", scandinavia), land("Faroe Islands", "Faroese", scandinavia),
    land("Estonia", "Estonian", north), land("Latvia", "Latvian", north),
    land("Lithuania", "Lithuanian", north), land("Poland", "Polish", east),
    land("Czech Republic", "Czech", east), land("Slovakia", "Slovak", east),
    land("Hungary", "Hungarian", east), land("Romania", "Romanian", east),
    land("Bulgaria", "Bulgarian", balkan), land("Yugoslavia", "Yugoslav", balkan),
    land("Croatia", "Croatian", balkan), land("Slovenia", "Slovenian", balkan),
    land("Bosnia", "Bosnian", balkan), land("Macedonia", "Macedonian", balkan),
    land("Albania", "Albanian", balkan), land("Greece", "Greek", south, true),
    land("Turkey", "Turkish", south), land("Cyprus", "Cypriot", south),
    land("Malta", "Maltese", south), land("Israel", "Israeli", south),
    land("Russia", "Russian", russian), land("Ukraine", "Ukrainian", russian),
    land("Bielorussia", "Belarusian", russian), land("Moldova", "Moldovan", russian),
    land("Georgia", "Georgian", russian), land("Armenia", "Armenian", russian),
    land("Azerbaijan", "Azerbaijani", russian)]

  ofOtherContinents* = {
    "AFRICA": @[land("Morocco", "Moroccan", "NORTH AFRICA"),
                land("Tunisia", "Tunisian", "NORTH AFRICA"),
                land("Egypt", "Egyptian", "NORTH AFRICA"),
                land("Algeria", "Algerian", "NORTH AFRICA"),
                land("Nigeria", "Nigerian", "CENTRAL AFRICA"),
                land("Cameroon", "Cameroonian", "CENTRAL AFRICA"),
                land("Ghana", "Ghanaian", "CENTRAL AFRICA"),
                land("Angola", "Angolan", "SOUTH AFRICA"),
                land("Mozambique", "Mozambican", "SOUTH AFRICA"),
                land("South Africa", "South African", "SOUTH AFRICA")],
    "ASIA": @[land("Japan", "Japanese", "ASIA"), land("South Korea", "South Korean", "ASIA"),
              land("China", "Chinese", "ASIA"), land("Iran", "Iranian", "MIDDLE EAST"),
              land("Saudi Arabia", "Saudi", "MIDDLE EAST"),
              land("Kuwait", "Kuwaiti", "MIDDLE EAST")],
    "CONCACAF": @[land("USA", "American", "NORTH AMERICA"),
                  land("Canada", "Canadian", "NORTH AMERICA"),
                  land("Mexico", "Mexican", "CENTRAL AMERICA"),
                  land("Costa Rica", "Costa Rican", "CENTRAL AMERICA"),
                  land("Jamaica", "Jamaican", "CARIBBEAN"),
                  land("Trinidad", "Trinidadian", "CARIBBEAN")],
    "OCEANIA": @[land("Australia", "Australian", "OCEANIA"),
                 land("New Zealand", "New Zealander", "OCEANIA")],
    "SOUTH AMERICA": @[land("Brazil", "Brazilian", "BRAZIL"),
                       land("Argentina", "Argentinian", "SOUTH AMERICA"),
                       land("Uruguay", "Uruguayan", "SOUTH AMERICA"),
                       land("Paraguay", "Paraguayan", "SOUTH AMERICA"),
                       land("Colombia", "Colombian", "SOUTH AMERICA"),
                       land("Chile", "Chilean", "SOUTH AMERICA"),
                       land("Peru", "Peruvian", "SOUTH AMERICA"),
                       land("Ecuador", "Ecuadorian", "SOUTH AMERICA"),
                       land("Bolivia", "Bolivian", "SOUTH AMERICA")]}

  extinct* = @[
    ## Those that are no more, but were in the finals of tournaments.
    land("West Germany", "", "WESTERN EUROPE", shortName = "W Germany"),
    land("Soviet Union", "", "EASTERN EUROPE", shortName = "USSR"),
    land("Czechoslovakia", "", "EASTERN EUROPE")]

  withLeagues* = @[
    leagues("England", shape(englishPremier, 20), shape(englishFirst, 24),
            shape(englishSecond, 24), shape(englishThird, 24), lower("ENL")),
    leagues("Scotland", shape(scottishPremier, 10), shape(scottishFirst, 10),
            shape(scottishSecond, 10), shape(scottishThird, 10), lower("SNL")),
    leagues("Germany", shape(germanFirst, 18), shape(germanSecond, 18), lower("GNL")),
    leagues("France", shape(frenchFirst, 18), shape(frenchSecond, 22), lower("FNL")),
    leagues("Italy", shape(italianFirst, 18), shape(italianSecond, 20), lower("ISC")),
    leagues("Spain", shape(spanishFirst, 20), shape(spanishSecond, 22), lower("SPN")),
    leagues("Holland", shape(dutchFirst, 18), shape(dutchSecond, 18), lower("HNL")),
    leagues("Belgium", shape(belgianFirst, 18), shape(belgianSecond, 18), lower("BNL")),
    leagues("Portugal", shape(portugueseFirst, 18), shape(portugueseSecond, 18), lower("PNL"))]

# --- Made up teams ---

type
  Team* = object
    name*, shortName*, nationality*: string
    home*: string ## the country of a club, or the continent of a country
    region*: string ## of a country
    town*, ground*: string
    division*: string ## its code; "" for none
    isInLeague*: bool ## Does its division have matches?
    level*: int ## how good it is, from 1 to 20; 0 for those that only stand for something
    position*: int ## in its league last season
    isInUnion*, isUnder21*: bool
    x*, y*: int ## on the map; 0 for nowhere
  TeamList* = object
    countries*, clubs*: seq[Team]
    extinct: seq[Team] ## countries that are no more

const
  standIns = ["Minor Team", "Retired", "Non League", "Free Transfer", "Schoolboy"]
    ## What players belong to who are at no real club. ChampyToo asks for them by name, and takes
    ## the first team of all where it finds none.
  clubsAbroad = 6 ## in a country without leagues
  clubsOverseas = 2 ## outside of Europe
  colors = ["RED", "BLU", "GRN", "YEL", "WHI", "BLA", "ORA", "PUR", "CYA", "WIN"]
  formations = ["442N", "433N", "352N", "442A", "532N"]
  styles = ["PASS", "DRCT", "LONG", "CONT"]
  levels = 1 .. 20
  (levelsWithLeagues, levelsWithout) = (14 .. 18, 3 .. 18) ## of countries
  seatsPerLevel = 1500
  (leastNationalSeats, seatsPerNationalLevel) = (10_000, 4000)
    ## Some countries need room for the 60,000 who come to the final of the Champions League.
  (developed, developing) = (1, 2)
  wellOffFrom = 8 ## the level of a country
  realNames = {"Portugal": @["Sporting Lanterns", "Sporting Lisbon"], "England": @["Leicester"],
    "Belgium": @["Anderlecht"]}
    ## Those that ChampyToo or the original asks for. ChampyToo looks for the second one by its
    ## name, and the original by the start of that. The original gives up when it does not find the
    ## third one, who had won the League Cup in 1997, while England is not played. The last one is
    ## banned from Europe for a year.

func limit(level: int): int = clamp(level, levels.a, levels.b)

func toTeam(maker: var NameMaker; country: CountryNames; continent: string; level: int): Team =
  let x = maker.random.between(20, 100)
  let y = maker.random.between(20, 100)
  Team(name: country.name, shortName: country.shortName, nationality: country.nationality,
       home: continent, region: country.region, town: maker.makeTown, ground: maker.makeGround,
       level: level, isInUnion: country.isInUnion, x: x, y: y)

func makeClub(maker: var NameMaker; country: Team; division: string; level, position: int): Team =
  ## A club not too far from the middle of its country.
  const farthest = 6
  let town = maker.makeTown
  result = Team(name: maker.makeClub(town), home: country.name, town: town,
                ground: maker.makeGround, division: division, level: level.limit,
                position: position)
  result.shortName = town
  result.x = country.x + maker.random.swing(farthest)
  result.y = country.y + maker.random.swing(farthest)

func addLeagues(teams: var TeamList; maker: var NameMaker; country: Team; leagues: Leagues) =
  ## The clubs of each division are about as good as each other, and worse than those above.
  const (best, step, spread) = (16, 4, 3)
  for number, division in leagues.divisions:
    for place in 1 .. division.clubs:
      let level = best - step * number + maker.random.swing(spread)
      var club = maker.makeClub(country, division.code, level, place)
      club.isInLeague = division.hasMatches
      teams.clubs.add club

func findLeagues(country: string): Option[Leagues] =
  result = none(Leagues)
  for leagues in withLeagues:
    if leagues.country == country: return some(leagues)

func addClubs(teams: var TeamList; maker: var NameMaker; country: Team; count: int) =
  ## Without leagues of its own a country still has clubs, who play in Europe and sell players.
  for place in 1 .. count:
    let level = country.level - maker.random.below(4)
    teams.clubs.add maker.makeClub(country, "", level, place)

func addUnder21(teams: var TeamList; country: Team) =
  ## The original finds it by this name.
  var team = country
  team.name = country.name & " U21"
  (team.shortName, team.home, team.isUnder21) = (team.name, country.name, true)
  teams.clubs.add team

func useRealNames(teams: var TeamList) =
  ## Give the names to the first clubs of their countries.
  for (country, names) in realNames:
    var named = 0
    for club in teams.clubs.mitems:
      if club.home != country or named == names.len: continue
      (club.name, club.shortName) = (names[named], names[named])
      inc named

func makeTeams*(maker: var NameMaker): TeamList =
  result = TeamList()
  for name in standIns: result.clubs.add Team(name: name, shortName: name, town: name, ground: name)
  for names in ofEurope:
    let leagues = names.name.findLeagues
    let span = if leagues.isSome: levelsWithLeagues else: levelsWithout
    let country = maker.toTeam(names, "EUROPE", maker.random.between(span.a, span.b))
    result.countries.add country
    if leagues.isSome: result.addLeagues(maker, country, leagues.get)
    else: result.addClubs(maker, country, clubsAbroad)
    result.addUnder21(country)
  for (continent, countries) in ofOtherContinents:
    for names in countries:
      let level = maker.random.between(levelsWithout.a, levelsWithout.b)
      let country = maker.toTeam(names, continent, level)
      result.countries.add country
      result.addClubs(maker, country, clubsOverseas)
  result.useRealNames
  for names in extinct:
    result.extinct.add Team(name: names.name, shortName: names.shortName, home: "EXTINCT",
                            region: names.region)

func toRecord(team: Team; random: var Random): seq[Field] =
  let isCountry = team.region != ""
  let seats = if isCountry: leastNationalSeats + seatsPerNationalLevel * team.level
              else: seatsPerLevel * team.level + random.below(seatsPerLevel)
  let (text, background) = (random.pick(colors), random.pick(colors))
  @[field("UK Long Name", team.name), field("UK Short Name", team.shortName),
    field("UK description", team.nationality), field("Nation", team.home),
    field("Region", team.region),
    field("Developed", (if team.level >= wellOffFrom: developed else: developing)),
    field("X Co-ord", team.x), field("Y Co-ord", team.y), field("EEC Member", ord(team.isInUnion)),
    field("TCoef 89-93", 1000 * team.level), field("City or Area", team.town),
    field("Stadium Name", team.ground), field("Capacity", seats + random.below(seatsPerLevel)),
    field("Seating", seats), field("Following", team.level), field("Reputation", team.level),
    field("Blend", random.between(5, 15)), field("Formation", random.pick(formations)),
    field("Style", random.pick(styles)), field("Home Text Col", text),
    field("Home Back Col", (if background == text: "DGRY" else: background)),
    field("Away Text Col", "BLA"), field("Away Back Col", "WHI"),
    field("Division", team.division), field("Last Division", team.division),
    field("Last Position", team.position), field("Cash", 250 * team.level),
    field("League Std", (if isCountry: team.level else: 0)),
    field("Under 21", ord(team.isUnder21)), field("B team ?", 0), field("Transfer Record", 0),
    field("Essential", ord(team.level == 0))]

func toDatabase*(teams: TeamList; random: var Random): string =
  ## `TMDATA.DB1`. The clubs that stand for something come first.
  var records: seq[seq[Field]]
  for team in teams.clubs & teams.countries & teams.extinct: records.add team.toRecord(random)
  records.toDatabase(teamLayout)
