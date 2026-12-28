## What the board of a club, or the association of a country, thinks of its manager, and what
## changes when a manager comes or goes.

import std/options
import ../[games, teams]
import ../clubs/[distances, finances]
import ../competitions/[competition_ranks, tables]
import ../teams/lineups
import ../transfers/shortlists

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
  Outlook* = object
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
  usualFormation = 10 ## 4-4-2
  usualStyle = 1

func wealthyStanding*(game: Game; team: ClubId): int =
  ## How good and well known a team is, and how rich.
  template club: untyped = game.clubs[team]
  min(club.standing + club.wealth, bestStanding)

func security*(game: Game; team: ClubId; overflows = false): int =
  ## How safe the job of its manager is. Success gives him more matches to prove himself. The
  ## original has too little room for many of them, and for how safe an association then finds the
  ## job. The numbers then "overflow", and the job of one who has won a lot is not safe at all.
  template club: untyped = game.clubs[team]
  let trial = if club.isNational: countryTrial else: clubTrial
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

func judge*(game: Game; team: ClubId; overflows = false): Job =
  Job(security: game.security(team, overflows), demands: game.demands(team))

func seasonOf(date: Date): int =
  ## The year in which the season of a date began, for the associations: on 16 July.
  if (date.month, date.day) < (7, 16): date.year - 1 else: date.year

func findWayToTournament*(game: Game): FamousCompetition =
  ## Where countries play this season to be in the next tournament.
  if game.today.get.seasonOf mod 4 in 2 .. 3: europeanQualifiers else: worldCupQualifiers

func mayJudge*(game: Game; team: ClubId; outlook: Outlook): bool =
  ## Is it a time of the year when a board acts? Before the last matches of a season it waits, and
  ## an association waits for the end of a tournament and of the way there.
  let (year, month) = (game.today.get.year, game.today.get.month)
  if game.isNational(team):
    let isTournamentYear = game.today.get.seasonOf mod 2 != 0
    isTournamentYear and month notin 6 .. 7 or outlook.fate == cannotGoUp
  else:
    let firstMonth = if year == 1997: 9 else: 8
    month >= firstMonth or month <= 2 or not outlook.hasMatches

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

func forgetPlans(game: var Game; team: ClubId) =
  ## What the last manager wanted from the players does not count any more.
  game.clearShortlist(team)
  template club: untyped = game.clubs[team]
  for shirt in club.shirts.mitems: shirt.wearer = none(PlayerId)
  club.takeFormation(usualFormation)
  club.currentStyle = usualStyle
  club.captain = 1
  club.isCaptainChosen = false
  for i in 0 ..< club.squadSize:
    template status: untyped = game.players[club.squad[i].get].transferStatus
    if status in {forSale, wantsToGo, forLoan}: status = undecided

func engage*(game: var Game; team: ClubId; id: ManagerId) =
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
  game.forgetPlans(team)
