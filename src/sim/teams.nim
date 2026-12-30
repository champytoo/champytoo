## What kind of team a team is. National teams are teams too.

import bugs, games

func isReal*(game: Game; id: ClubId): bool =
  ## Is it a team that exists? Others are kept for the history of players.
  id notin game.standIns and game.clubs[id].continent != some(defunct)

func isNational*(club: Club): bool =
  ## Is it a national team, of any age?
  club.isUnder21 or club.continent.isSome

func isNational*(game: Game; id: ClubId): bool = game.clubs[id].isNational

func countryOf*(game: Game; id: ClubId): Option[ClubId] =
  ## Where a team is from. A national team is a country itself.
  if game.isNational(id): some(id) else: game.clubs[id].nation

func findHuman*(game: Game; id: ClubId): Option[HumanId] =
  ## The person who manages the team.
  let manager = game.clubs[id].manager
  if manager.isSome: game.managers[manager.get].human else: none(HumanId)

func isLedByHuman*(game: Game; id: ClubId): bool =
  ## Does a person manage the team who is not on holiday?
  let human = game.findHuman(id)
  human.isSome and not game.humans[human.get].isOnHoliday

func isReservesOfHuman*(game: Game; id: ClubId): bool =
  ## Is it the reserve team of a club that a person manages?
  if not game.clubs[id].isReserveTeam: return false
  for manager in game.managers.items:
    if manager.human.isSome and manager.club.isSome and
        game.clubs[manager.club.get].reserves == some(id): return true
  false

func hasLeader*(game: Game; orOnHoliday = false): bool =
  ## Does any person lead a team, or would if they were not on holiday?
  for id in game.clubs.ids:
    if game.isLedByHuman(id) or orOnHoliday and game.findHuman(id).isSome: return true
  false

func isPlayed*(game: Game; id: ClubId): bool =
  ## Is it in a division that is played match by match, or the national team of such a country?
  let division = game.clubs[id].division
  for league in game.leagues:
    if league.isPlayed:
      if id in league.nations or division.isSome and division.get in league.divisions: return true
  false

func nationOf*(game: Game; country: Country): ClubId = game.leagues[country].nations[0]
  ## The team of a country that can have leagues. If it has several, its clubs belong to the first.

func findCountry*(game: Game; nation: Option[ClubId]): Option[Country] =
  ## Which of the countries that can have leagues a nation is, by its first national team.
  for country in Country:
    template nations: untyped = game.leagues[country].nations
    if nations.len > 0 and nation == some(nations[0]): return some(country)
  none(Country)

func isBritish*(game: Game; nation: ClubId): bool =
  ## Is it a country of the British Isles?
  nation in game.leagues[england].nations or nation in game.leagues[scotland].nations

func isBritish*(game: Game; nation: Option[ClubId]): bool =
  nation.isSome and game.isBritish(nation.get)

func isFromElsewhere*(game: Game; team: ClubId; player: Player;
                      kept: set[Bug] = {}): bool =
  ## Is he from another part of the world than his team? With `strangersAtHome` the first team of a
  ## country is always in Asia, as the original looks this up in the wrong place.
  let isCountry = game.isNational(team) and not game.clubs[team].isUnder21
  let country = if isCountry: some(team) else: game.clubs[team].nation
  let homeRegion = if country.isNone or isCountry and strangersAtHome in kept: 0
                   else: game.clubs[country.get].region
  game.clubs[player.nation.get].region != homeRegion

func countStrangeness*(game: Game; team: ClubId; player: Player; limit: int;
                       kept: set[Bug]): int =
  ## What it costs a player to be from another part of the world than his team. The most that his
  ## age lets him adapt himself is `limit`.
  const most = 21
  if not game.isFromElsewhere(team, player, kept): 0
  else: most - min(player.attributes[adaptability], limit)

func isBelowDivisions*(game: Game; id: ClubId): bool =
  ## Is it a club below the divisions of a country that are played?
  let division = game.clubs[id].division
  for league in game.leagues:
    if league.isPlayed and division == some(league.lowerDivision): return true
  false

func isNationPlayed*(game: Game; nation: ClubId): bool =
  ## Is it a country whose leagues are played? Unlike `isPlayed`, this asks nothing of its team.
  for league in game.leagues:
    if league.isPlayed and nation in league.nations: return true
  false

func findUnder21*(game: Game; id: ClubId): Option[ClubId] =
  ## A country's team of players under 21.
  if not game.isNational(id): return none(ClubId)
  let name = game.clubs[id].englishLongName & " U21"
  for other, club in game.clubs:
    if club.isUnder21 and club.englishLongName == name: return some(other)
  none(ClubId)

func findContinent*(game: Game; id: ClubId): Option[Continent] =
  ## The continent of a club's country, or none for a team without a country.
  let nation = game.clubs[id].nation
  if nation.isSome: game.clubs[nation.get].continent else: none(Continent)

func motivationFor*(game: Game; club: ClubId): Option[int] =
  ## How well the manager of a club motivates, if he is not a person who plays.
  let manager = game.clubs[club].manager
  if manager.isSome and not game.isLedByHuman(club): some(game.managers[manager.get].motivation)
  else: none(int)
