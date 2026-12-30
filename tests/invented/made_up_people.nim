## The players and managers of the invented game.

import database_files, made_up_names, made_up_teams
import sim/random

type
  Role = enum goalkeeper, defender, midfielder, attacker
  Person* = object
    first*, family*: string
    country*, club*: string
    born*: tuple[day, month, year: int]
    caps*, goals*: int
    joined*: tuple[month, year: int]
    role: Role
    ability: int

const
  squad = [goalkeeper, goalkeeper, goalkeeper, defender, defender, defender, defender, defender,
           defender, defender, defender, midfielder, midfielder, midfielder, midfielder,
           midfielder, midfielder, midfielder, midfielder, attacker, attacker, attacker, attacker,
           attacker]
  known = [goalkeeper, defender, midfielder, attacker] ## players of a club without a league
  roleFields: array[Role, string] = ["Goalkeeper", "Defence", "Midfield", "Attack"]
  betweenFields = ["Sweeper", "Anchor", "Support"]
  sideFields = ["Right Sided", "Left Sided", "Central"]
  mostForeigners = 12 ## One player in so many is from abroad.
  singleNames = 30 ## One in so many has only one name.
  thisYear = 97
  (leastAbility, usualMost, mostAbility) = (20, 190, 200)
  (abilityPerLevel, abilitySwing) = (8, 25) ## from the level of a club, and by chance
  (goodEnough, mostCaps) = (140, 40) ## Whoever is better than that may have been capped.
  (atHome, elsewhere) = (2, 0) ## what the database says about the places that somebody plays at

func makePerson(maker: var NameMaker; country, club: string; ages: Slice[int]): Person =
  let name = maker.makePerson
  result = Person(first: name.first, family: name.family, country: country, club: club)
  result.born = (maker.random.between(1, 28), maker.random.between(1, 12),
                 thisYear - maker.random.between(ages.a, ages.b))
  result.joined = (maker.random.between(1, 12), maker.random.between(92, 96))

func makePlayer(maker: var NameMaker; club: Team; role: Role; countries: seq[Team]): Person =
  let country = if maker.random.isOneIn(mostForeigners): maker.random.pick(countries).name
                else: club.home
  result = maker.makePerson(country, club.name, ages = 16 .. 34)
  if maker.random.isOneIn(singleNames): result.first = ""
  result.role = role
  result.ability = clamp(abilityPerLevel * club.level + leastAbility +
                         maker.random.swing(abilitySwing), leastAbility, usualMost)
  if result.ability > goodEnough and maker.random.isOneIn(2):
    result.caps = maker.random.between(1, mostCaps)
    if role == attacker: result.goals = result.caps div 3

func makePlayers*(maker: var NameMaker; teams: TeamList): seq[Person] =
  ## A whole squad for each club of a league, and a few for all others.
  result = @[]
  for club in teams.clubs:
    if club.level == 0 or club.isUnder21: continue
    if club.isInLeague:
      for role in squad: result.add maker.makePlayer(club, role, teams.countries)
    else:
      for role in known: result.add maker.makePlayer(club, role, teams.countries)

func monthOf(month: tuple[month, year: int]): string = $month.month & "." & $month.year

func birthday*(person: Person): string =
  $person.born.day & "." & $person.born.month & "." & $person.born.year

func toRecord(person: Person; random: var Random): seq[Field] =
  let side = random.below(sideFields.len)
  result = @[
    field("Nation", person.country), field("Current Club", person.club),
    field("Date Joined", person.joined.monthOf), field("Contract Ends", "6." & random.pick(
      ["98", "99", "00", "01"])),
    field("First Name", person.first), field("Second Name", person.family),
    field("Caps", person.caps), field("Goals", person.goals),
    field("Age", thisYear - person.born.year), field("Date of Birth", person.birthday),
    field("Ability", person.ability),
    field("Potential", min(mostAbility, person.ability + random.below(30))),
    field("Reputation", min(mostAbility, person.ability + random.below(10)))]
  func rate(isAtHome: bool): int = (if isAtHome: atHome else: elsewhere)
  for role, name in roleFields: result.add field(name, rate(role == person.role))
  for name in betweenFields: result.add field(name, elsewhere)
  for number, name in sideFields:
    result.add field(name, rate(person.role != goalkeeper and number == side))
  for name in attributes: result.add field(name[1 .. ^1], random.between(5, 18))

func toDatabase*(players: seq[Person]; random: var Random): string =
  ## `PLAYERS.DB1`.
  var records: seq[seq[Field]]
  for player in players: records.add player.toRecord(random)
  records.toDatabase(playerLayout)

func toRecord(person: Person; club, nationalJob: string; level: int;
              random: var Random): seq[Field] =
  let joined = person.joined.monthOf
  @[field("Nation", person.country), field("Favoured Club", club), field("Current Club", club),
    field("National Job", nationalJob), field("Date Joined", if club == "": "" else: joined),
    field("Date Started", if nationalJob == "": "" else: joined),
    field("Board Conf.", random.between(40, 80)),
    field("Playing ?", 0), field("First Name", person.first), field("Second Name", person.family),
    field("Yrs In Game", random.between(1, 30)), field("Motivating Abil", random.between(50, 180)),
    field("Judgement", random.between(50, 180)), field("Reputation", 9 * level),
    field("Formation", "442N"), field("Style", "PASS")]

func makeManagers*(maker: var NameMaker; teams: TeamList): string =
  ## `MGDATA.DB1`: one for each club of a league and each country, and some without work. Some came
  ## this year, and a few clubs have two, as in the original's.
  const
    (unemployed, theirLevel) = (40, 5)
    (newcomers, withTwo) = (8, 60) # one in so many
  var records: seq[seq[Field]]
  proc add(maker: var NameMaker; country, club, nationalJob: string; level: int) =
    var person = maker.makePerson(country, club, ages = 38 .. 62)
    if maker.random.isOneIn(newcomers): person.joined = (maker.random.between(1, 6), thisYear)
    records.add person.toRecord(club, nationalJob, level, maker.random)
  for club in teams.clubs:
    if club.isInLeague:
      for _ in 0 .. ord(maker.random.isOneIn(withTwo)):
        maker.add(club.home, club.name, "", club.level)
  for country in teams.countries: maker.add(country.name, "", country.name, country.level)
  for _ in 1 .. unemployed: maker.add(maker.random.pick(teams.countries).name, "", "",
                                       theirLevel)
  records.toDatabase(managerLayout)
