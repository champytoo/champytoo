## The clubs and countries of the invented game.

import std/options
import sim/random
import database_file, database_layouts, made_up_names, world_map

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
    ## What players belong to who are at no real club. The port asks for them by name, and takes the
    ## first team of all where it finds none.
  clubsAbroad = 6 ## in a country without leagues
  clubsOverseas = 2 ## outside of Europe
  colors = ["RED", "BLU", "GRN", "YEL", "WHI", "BLA", "ORA", "PUR", "CYA", "WIN"]
  formations = ["442N", "433N", "352N", "442A", "532N"]
  styles = ["PASS", "DRCT", "LONG", "CONT"]
  levels = 1 .. 20
  seatsPerLevel = 1500
  (leastNationalSeats, seatsPerNationalLevel) = (10_000, 4000)
    ## Some countries need room for the 60,000 who come to the final of the Champions League.
  (developed, developing) = (1, 2)
  wellOffFrom = 8 ## the level of a country
  alike = ["Sporting Lanterns", "Sporting Lisbon"]
    ## The port asks for the second one by its name, and the original by the start of that.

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

func nameAlike(teams: var TeamList) =
  ## Give the names to the first clubs of Portugal.
  var named = 0
  for club in teams.clubs.mitems:
    if club.home == "Portugal" and named < alike.len:
      (club.name, club.shortName) = (alike[named], alike[named])
      inc named

func makeTeams*(maker: var NameMaker): TeamList =
  result = TeamList()
  for name in standIns: result.clubs.add Team(name: name, shortName: name, town: name, ground: name)
  for names in ofEurope:
    let leagues = names.name.findLeagues
    let level = if leagues.isSome: maker.random.between(14, 18) else: maker.random.between(3, 18)
    let country = maker.toTeam(names, "EUROPE", level)
    result.countries.add country
    if leagues.isSome: result.addLeagues(maker, country, leagues.get)
    else: result.addClubs(maker, country, clubsAbroad)
    result.addUnder21(country)
  for (continent, countries) in ofOtherContinents:
    for names in countries:
      let country = maker.toTeam(names, continent, maker.random.between(3, 18))
      result.countries.add country
      result.addClubs(maker, country, clubsOverseas)
  result.nameAlike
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
