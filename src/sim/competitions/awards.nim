## The awards of a season and of a month, and who gets them.

import std/options
import ../[games, teams]
import ../teams/squads
import competition_ranks

# --- Awards ---
# What players, managers and clubs are honored with, at the end of each season and month.

type
  PlayerAward* = enum
    ## What a player can win in each country, named after those who choose him.
    byWriters, byPlayers
    toYoungPlayer ## chosen by the players too
  Winner* = object
    ## Somebody as he was when he won.
    firstName*, secondName*: string
    club*: ClubId
  DivisionAwards* = object
    manager*, topScorer*: Winner
    goals*: int
  CountryAwards* = object
    players*: array[PlayerAward, Winner]
    divisions*: seq[DivisionAwards]
    fairPlay*: ClubId
  AnnualAwards* = object
    season*: Option[int] ## the year in which it began; none if there were no awards
    european*: Winner
    countries*: array[Country, CountryAwards]
  MonthlyAward* = object
    ## The manager of the month in a division, and where they were then.
    manager*: ManagerId
    club*: ClubId
  MonthlyAwards* = array[1 .. 12, array[Country, seq[Option[MonthlyAward]]]]
    ## The last ones of each month of the year, for each division of a country.
  PastMonthlyAward* = object
    ## The same, which still says who it was when he has long been gone.
    manager*: ManagerId
    firstName*, secondName*: string
    club*: ClubId
  SeasonMonths* = object
    ## The managers of the month of a season.
    season*: int
    awards*: array[1 .. 12, array[Country, seq[Option[PastMonthlyAward]]]]

const awardOrder* = [england, italy, scotland, germany, france, spain, netherlands, belgium,
                     portugal].complete ## in which countries follow each other for awards

func isGiven*(awards: AnnualAwards): bool = awards.season.isSome

func remember(game: Game; award: Option[MonthlyAward]): Option[PastMonthlyAward] =
  if award.isNone: return none(PastMonthlyAward)
  template manager: untyped = game.managers[award.get.manager]
  some(PastMonthlyAward(manager: award.get.manager, firstName: manager.firstName,
                        secondName: manager.secondName, club: award.get.club))

func remember*(game: Game; months: MonthlyAwards): SeasonMonths =
  ## The awards of this season with all that is only known as long as the managers are in the game.
  result.season = game.season
  for month, countries in months:
    for country, awards in countries:
      for award in awards: result.awards[month][country].add game.remember(award)

func findManager*(game: Game; award: PastMonthlyAward): Option[ManagerId] =
  ## The one who won it, if he is still in the game. Else somebody with another name has his number.
  template manager: untyped = game.managers[award.manager]
  if (manager.firstName, manager.secondName) == (award.firstName, award.secondName):
    some(award.manager)
  else: none(ManagerId)

func listPlayed*(game: Game): seq[Country] =
  ## The countries whose leagues are played.
  result = @[]
  for country in awardOrder:
    if game.leagues[country].isPlayed: result.add country

func findCountry*(game: Game; club: ClubId): Option[Country] =
  ## The country that a club plays in, if it is one that can have leagues.
  let nation = game.clubs[club].nation
  for country in awardOrder:
    if nation == some(game.leagues[country].nations[0]): return some(country)
  none(Country)

func chooseFirst*(game: Game; withWinner: set[Country]): Option[Country] =
  ## The country to show awards of first, which has a winner if any does: that of the first person
  ## who plays and has a club in one, or else the last, but England rather than Italy or Scotland.
  const byImportance = [portugal, belgium, netherlands, spain, france, germany, england, italy,
                        scotland].complete
  for human in game.humans.items:
    let club = game.managers[human.manager].club
    let country = if club.isSome: game.findCountry(club.get) else: none(Country)
    if country.isSome and country.get in withWinner: return country
  for mustHaveWinner in [true, false]:
    for country in byImportance:
      if game.leagues[country].isPlayed and (country in withWinner or not mustHaveWinner):
        return some(country)
  none(Country)

func countryAfter*(game: Game; country: Country): Country =
  ## The next country whose leagues are played, and after the last one the first.
  let played = game.listPlayed
  played[(played.find(country) + 1) mod played.len]

# --- Honors ---
# Who gets the awards of a season and of a month.

type
  DivisionSeason* = object
    ## Who took part in a division.
    teams*: seq[ClubId]
    players*: seq[tuple[id: PlayerId; record: PlayingRecord]] ## what each did there
  Honors* = object
    ## Who gets what in a country at the end of a season.
    players*: array[PlayerAward, Option[PlayerId]]
    managers*: seq[Option[ManagerId]] ## for each division
    topScorers*: seq[Option[PlayerId]]
    goals*: seq[int] ## of those
    fairPlay*: Option[ClubId]
  Leader[Id] = object
    ## The best one so far.
    id: Option[Id]
    value: int

const
  fullLeagueSeason = 30 ## matches; who has played less gets a smaller part of his average
  fullCupSeason = 8 ## the same for European and national matches
  (europeanWeight, nationalWeight, levelWeight, allWeights) = (5, 3, 10, 11)
  pointsPerGoal = 5
  pointsPerAssist = 5
  freeYellowCards = 3 ## these do not count against a player
  freeRedCards = 1
  (pointsPerYellow, pointsPerRed) = (25, 50)
  europeanReputation* = 175 ## that the footballer of the year in Europe has at least
  leastReputation = 120 ## the same for the best in a country
  reputationPerStandard = 10
  youngDifference = 20

func challenge[Id](leader: var Leader[Id]; id: Id; value: int) =
  ## Put somebody better in the leader's place. Of several who are as good, the first one stays.
  if leader.id.isNone or value > leader.value: leader = Leader[Id](id: some(id), value: value)

func averageOf(record: PlayingRecord; fullSeason: int): int =
  ## The average rating, or a part of it if there were few matches.
  record.averageRating.get(0) * min(record.games, fullSeason) div fullSeason

func rateInEurope(player: Player; countsRareMatches: bool): int =
  ## How good his season was, with his matches in Europe and for his country.
  var league = player.domesticSeason.averageOf(fullLeagueSeason)
  var european = player.europeanSeason.averageOf(fullCupSeason)
  var national = player.nationalSeason.averageOf(fullCupSeason)
  if countsRareMatches: # the original mixes up which number it makes smaller
    if player.nationalSeason.games < fullCupSeason: league = national
    elif player.europeanSeason.games < fullCupSeason: league = european
    european = player.europeanSeason.averageRating.get(0)
    national = player.nationalSeason.averageRating.get(0)
  (league + europeanWeight * european + nationalWeight * national +
    levelWeight * player.usualLevel) div allWeights

func findBestEuropean*(game: Game; countsRareMatches = false): Option[PlayerId] =
  ## The European footballer of the year, who does not play in a lower division.
  var best: Leader[PlayerId]
  for id, player in game.players:
    let isEuropean = game.clubs[player.nation.get].continent == some(europe)
    if isEuropean and game.findTier(player.club.get) == 0:
      best.challenge(id, player.rateInEurope(countsRareMatches))
  best.id

func rateAverage(game: Game; season: PlayingRecord): int =
  ## The average rating, as if he had been rated as usual in the matches that he has missed.
  let average = season.averageRating.get(game.usualRating)
  let missed = max(0, fullLeagueSeason - season.games)
  if missed == 0: average
  else: (season.games * average + missed * game.usualRating) div fullLeagueSeason

func countAgainst(season: PlayingRecord): int =
  ## What his cards cost a player.
  pointsPerYellow * max(0, season.yellowCards - freeYellowCards) +
    pointsPerRed * max(0, season.redCards - freeRedCards)

func choosePlayers(game: Game; country: Country; division: DivisionSeason):
                   array[PlayerAward, Option[PlayerId]] =
  ## The best players of a first division, whose national matches count too.
  let oldestYoung = if country == italy: 24 else: 21
  var best: array[PlayerAward, Leader[PlayerId]]
  for (id, record) in division.players:
    template player: untyped = game.players[id]
    let season = record + player.nationalSeason
    let average = game.rateAverage(season)
    best[byWriters].challenge(id, pointsPerGoal * season.goals +
                              pointsPerAssist * season.assists + average)
    let rating = average - season.countAgainst
    best[byPlayers].challenge(id, rating)
    if player.age(game.today.get) <= oldestYoung and game.isPlayed(player.nation.get):
      best[toYoungPlayer].challenge(id, rating)
  result = default(array[PlayerAward, Option[PlayerId]])
  for award, leader in best: result[award] = leader.id

func findFairest*(game: Game; country: Country; rewardsFouls: bool): Option[ClubId] =
  ## The club whose players have the fewest disciplinary points; in the original, the most.
  var best: Leader[ClubId]
  for id, club in game.clubs:
    if game.isNational(id) or not game.isPlayed(id) or
        club.nation != some(game.leagues[country].nations[0]): continue
    var points = 0
    for player in club.squadPlayers: points += game.players[player].domesticSeason.discipline
    best.challenge(id, if rewardsFouls: points else: -points)
  best.id

func chooseHonors*(game: Game; country: Country; divisions: seq[DivisionSeason];
                   rewardsFouls = false): Honors =
  ## Who gets the awards of a country, from its divisions in order.
  result.players = game.choosePlayers(country, divisions[0])
  for division in divisions:
    var scorer: Leader[PlayerId]
    for (id, record) in division.players: scorer.challenge(id, record.goals)
    result.topScorers.add scorer.id
    result.goals.add scorer.value
    var best: Leader[ManagerId]
    for id, manager in game.managers:
      if manager.club.isSome and manager.club.get in division.teams:
        best.challenge(id, manager.points)
    result.managers.add best.id
  result.fairPlay = game.findFairest(country, rewardsFouls)

func reputationFor*(standard: int): int = reputationPerStandard * standard
  ## The reputation that the best manager of a division has at least, by how good that is.

func reputationFor*(award: PlayerAward; standard: int): int =
  ## The same for the best players of a first division.
  result = max(leastReputation, standard.reputationFor)
  if award == toYoungPlayer: result -= youngDifference

func hasMonthlyAwards*(country: Country; month: int): bool =
  ## The season in Italy begins too late for a manager of August.
  country != italy or month != 8

func findManagerOfMonth*(game: Game; teams: seq[ClubId]): Option[ManagerId] =
  ## Who has done best this month in a division.
  var best: Leader[ManagerId]
  for id, manager in game.managers:
    if manager.club.isSome and manager.club.get in teams:
      best.challenge(id, manager.monthPoints)
  best.id
