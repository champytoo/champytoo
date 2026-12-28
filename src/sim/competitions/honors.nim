## Who gets the awards of a season and of a month.

import std/options
import ../[games, teams]
import ../teams/squads
import awards, competition_ranks

type
  DivisionSeason* = object
    ## Who took part in a division.
    teams*: seq[ClubId]
    players*: seq[tuple[id: PlayerId, record: PlayingRecord]] ## what each did there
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
