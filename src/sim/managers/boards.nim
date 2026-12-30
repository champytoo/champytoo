## What boards of clubs and associations of countries expect, and what they think of their managers.

import std/options
import ../[bugs, clubs, games, lists, teams]
import ../clubs/finances
import ../competitions/[competition_ranks, tables]
import ../countries/tournaments
import ../teams/[lineups, squads]
import ../transfers/shortlists

# --- Boards ---
# What the board of a club, or the association of a country, thinks of its manager, and what
# changes when a manager comes or goes.

type
  Finances* = object
    ## The money of a club, as its board sees it.
    funds*: float
    lastProfit*: float ## in the last month; below 0 if it was a loss
    comfortable*: float ## what it should have
    mostDebt*: float ## below 0
  Job* = object
    ## How well a manager sits at a team.
    security*: int ## how content the board is, up to 10000
    demands*: int ## how content it wants to be
  Hopes* = object
    ## What a board may still hope for this season.
    hasMatches*: bool ## that count for something
    fate*: Fate ## of a country in the group where it plays for a tournament

const
  # So many matches the board looks more at what it expected of the manager than at what he does.
  clubTrial = 50
  countryTrial = 5
  mostToProve = 127 ## matches: more of them do not make a job safer
  confidencePerReputation = 25 ## a club has at least that much in a well known manager

  usualDemands = 2500
  extraDemands = 1000 ## of Italians and Spaniards
  demandsPerStanding = 5
  demandsPerYear = 250
  mostDemands = 4000
  (moods, moodStep) = (6, 50)

  bestStanding = 200
  leastFirstConfidence = 5000

func wealthyStanding*(game: Game; team: ClubId): int =
  ## How good and well known a team is, and how rich.
  template club: untyped = game.clubs[team]
  min(club.standing + club.wealth, bestStanding)

func security*(game: Game; team: ClubId; kept: set[Bug] = {}): int =
  ## How safe the job of its manager is. Success gives him more matches to prove himself. The
  ## original has too little room for many of them, and for how safe an association then finds the
  ## job. The numbers then "overflow", and the job of one who has won a lot is not safe at all.
  template club: untyped = game.clubs[team]
  let trial = if club.isNational: countryTrial else: clubTrial
  let overflows = overflowingTrust in kept
  let toProve = if overflows: wrapByte(club.matchesToProve)
                else: min(club.matchesToProve, mostToProve)
  result = max(club.confidence, club.pastConfidence)
  if result < club.trust:
    result = (result * (trial - toProve) + club.trust * toProve) div trial
    if overflows: result = wrapShort(result)
  if not club.isNational and club.manager.isSome:
    result = max(result, game.managers[club.manager.get].reputation * confidencePerReputation)

func mendTrials*(game: var Game) =
  ## The original counts at most 127 matches in which a manager can prove himself, and goes on below
  ## 0: 130 are -126. Make them what they should be in one of its saved games.
  const byteValues = 256
  for club in game.clubs.items.mitems:
    if club.matchesToProve < 0: club.matchesToProve += byteValues

func findFinances*(game: Game; team: ClubId; lastProfit: float): Finances =
  const (comfortable, mostDebt) = ([1e7, 3e6, 5e5, 2.5e5], -5e4) # by division, from the first
  Finances(funds: game.clubs[team].countFunds, lastProfit: lastProfit,
           comfortable: comfortable[game.findTier(team)],
           mostDebt: mostDebt)

func isDemanding(game: Game; team: ClubId): bool =
  ## Is it from a country where nobody waits long for success?
  for country in [italy, spain]:
    if game.countryOf(team).get(team) in game.leagues[country].nations: return true
  false

func demands*(game: Game; team: ClubId): int =
  ## How safe the job has to be, or the board looks for somebody else.
  template club: untyped = game.clubs[team]
  min(mostDemands, usualDemands + (if game.isDemanding(team): extraDemands else: 0) +
      club.personality mod moods * moodStep + demandsPerStanding * game.wealthyStanding(team) +
      club.monthsInCharge * demandsPerYear div 12)

func judge*(game: Game; team: ClubId; kept: set[Bug] = {}): Job =
  Job(security: game.security(team, kept), demands: game.demands(team))

func findWayToTournament*(game: Game): FamousCompetition =
  ## Where countries play this season to be in the next tournament.
  case game.today.get.seasonOf.inFourYears
  of afterWorldCup, withEuropeanChampionship: europeanQualifiers
  of afterEuropeanChampionship, withWorldCup: worldCupQualifiers

func mayJudge*(game: Game; team: ClubId; hopes: Hopes): bool =
  ## Is it a time of the year when a board acts? Before the last matches of a season it waits, and
  ## an association waits for the end of a tournament and of the way there.
  let (year, month) = (game.today.get.year, game.today.get.month)
  if game.isNational(team):
    game.today.get.seasonOf.endsWithTournament and month notin 6 .. 7 or hopes.fate == cannotGoUp
  else:
    let firstMonth = if year == game.firstSeason: 9 else: 8
    month >= firstMonth or month <= 2 or not hopes.hasMatches

func dismiss*(game: var Game; team: ClubId) =
  ## Its manager has to go, or wants to. If it has none, nobody was there last from now on.
  template club: untyped = game.clubs[team]
  if club.manager.isSome:
    template manager: untyped = game.managers[club.manager.get]
    if game.isNational(team):
      manager.nationalTeam = none(ClubId)
      manager.lastNationalTeam = some(team)
    else:
      manager.club = none(ClubId)
      manager.lastClub = some(team)
  club.lastManager = club.manager
  club.manager = none(ManagerId)
  club.daysVacant = 0

func expectPlace*(table: LeagueTable; team: ClubId; expected: int): int =
  ## The place that the board of a club wants from a new manager: the more matches are played, the
  ## less it is the one that it wanted before.
  for i, line in table.lines:
    if line.club == team:
      return ((i + 1) * line.played + expected * (table.matches - line.played)) div
        max(1, table.matches)
  expected

func forgetPlans(game: var Game; team: ClubId; kept: set[Bug]) =
  ## What the last manager wanted from the players does not count any more. The players of a country
  ## belong to their clubs, but the original takes them off the lists there too.
  game.clearShortlist(team)
  game.clubs[team].forgetTactics
  if game.isNational(team) and unlistedInternationals notin kept: return
  for member in game.clubs[team].squadPlayers:
    template status: untyped = game.players[member].transferStatus
    if status in {forSale, wantsToGo, forLoan}: status = undecided

func takeOffLists*(game: var Game; team: ClubId) =
  ## A person leaves a club: whom they have listed is no longer for sale, and prices that they have
  ## set follow what the players are worth. Whoever asks to go still does.
  if game.isNational(team): return
  for member in game.clubs[team].squadPlayers:
    template player: untyped = game.players[member]
    if player.transferStatus in {forSale, forLoan}: player.transferStatus = undecided
    if player.isPriceFixed: (player.isPriceFixed, player.askingPrice) = (false, 0.0)

func engage*(game: var Game; team: ClubId; id: ManagerId; kept: set[Bug]) =
  ## Let a manager begin at a team without one.
  template club: untyped = game.clubs[team]
  template manager: untyped = game.managers[id]
  let isNational = game.isNational(team)
  club.manager = some(id)
  if isNational: manager.nationalTeam = some(team) else: manager.club = some(team)
  club.monthsInCharge = 0
  club.matchesToProve = if isNational: countryTrial else: manager.reputation div 2
  club.confidence = max(manager.reputation * 2 * confidencePerReputation, leastFirstConfidence)
  club.pastConfidence = if isNational: 0 else: club.confidence
  club.trust = club.confidence
  game.forgetPlans(team, kept)

# --- Expectations ---
# What place each team should reach in a competition, by how good and rich it is.

type Expectation = object
  team*: ClubId
  place*: int ## from 1

func expectInLeague(game: Game; team: ClubId; rank, teams: int): int =
  ## The rank, but nobody is thought to be far down. The last season counts as much as that.
  let place = rank * 5 div 6
  template club: untyped = game.clubs[team]
  let before = if club.division == club.lastDivision: club.lastPosition else: teams div 2
  (place + before) div 2

func expectPlaces*(game: Game; competition: CompetitionId; teams: seq[ClubId];
                   standings: seq[int]): seq[Expectation] =
  ## `standings` has a number for each of the teams.
  type Candidate = tuple[team: ClubId; standing: int]
  var candidates: seq[Candidate]
  for i, team in teams: candidates.add (team, standings[i])
  candidates.sortBySwapping(proc (one, other: Candidate): bool = one.standing > other.standing)
  result = @[]
  for i, candidate in candidates:
    let rank = i + 1
    let place = if game.competitions[competition].kind == league:
                  game.expectInLeague(candidate.team, rank, teams.len)
                else: rank
    result.add Expectation(team: candidate.team, place: place)

# --- League positions ---
# What the place of a club in its league means to its board.

const
  (worthOfLast, worthOfBest) = (5000, 8000) ## of a place in the table
  lossPerPercent = 55 ## of the way down the table
  expectationWeight = 4000
  matchesInFive = 5 ## the board is silent before one in so many was played
  matchesBetween = 10

func judgePosition*(table: LeagueTable; place, expected: int): int =
  ## How content a board is with a place in the table, counted from 1, up to 10000. More is allowed
  ## to a club from which not much was expected.
  let teams = table.lines.len
  let percent = clamp(place * 100 div max(1, teams), 1, 100)
  let worth = max(worthOfLast, worthOfBest - lossPerPercent * percent)
  let tolerance = min(teams, teams * 100 div max(1, 300 - 25 * expected))
  clamp(worth + (expected - place) * expectationWeight div tolerance, 1, mostConfidence)

func rememberVerdict*(club: var Club; verdict: int; table: LeagueTable; played: int) =
  ## Move the board's opinion of the season towards a verdict, the more of it was played.
  let half = table.matches div 2
  let counted = min(played, half)
  club.pastConfidence = (verdict * counted + club.pastConfidence * (half - counted)) div half

func isTimeToComment*(club: Club; table: LeagueTable; played: int): bool =
  ## Does the board say what it thinks? It does so after every tenth match.
  played >= table.matches div matchesInFive and
    played mod matchesBetween == club.personality mod matchesBetween
