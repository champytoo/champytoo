## When friendly matches can be, and whether another team wants to play one.

import std/options
import ../[games, teams]
import fixtures

const
  leastNotice = 2 ## days
  leastNationalNotice = 30
  daysBefore = 1 ## that have to be free
  daysAfter = 2
  nationalDaysAfter = 7
  homeAdvantage = 20 ## in standing
  perCancelledFriendly = 10
  mostDifference = 100

func isTaken(game: Game; team: ClubId; date: Date; daysApart: int; fixturesOn: FixturesOn;
             leagueDays: LeagueDays): bool =
  ## Does a team play on a day near that of a friendly match? Another friendly one matters only if
  ## it is at most a day later.
  let fixtures = fixturesOn(date, some(team))
  if fixtures.len > 0: return daysApart <= 1 or fixtures[0].competition notin game.friendlies
  not game.isNational(team) and game.isPlayed(team) and
    leagueDays(date, game.clubs[team].division.get) != freeDay

func isInternationalDay(game: Game; date: Date): bool =
  ## Do countries play friendly matches on this day?
  for round in game.competitions[game.famous[internationalFriendlies]].rounds:
    if round.date == some(date): return true
  false

func canPlayFriendly*(game: Game; team: ClubId; date: Date; fixturesOn: FixturesOn;
                      leagueDays: LeagueDays): bool =
  ## Is a day good for a friendly match of a team?
  let isNational = game.isNational(team)
  let notice = if isNational: leastNationalNotice else: leastNotice
  if game.today.get.daysUntil(date) < notice: return false
  for daysApart in -daysBefore .. (if isNational: nationalDaysAfter else: daysAfter):
    if game.isTaken(team, date.daysLater(daysApart), daysApart, fixturesOn, leagueDays):
      return false
  not isNational or game.isInternationalDay(date)

func willMeetAnyway(game: Game; team, opponent: ClubId; fixturesOn: FixturesOn): bool =
  ## Do they play each other later this season? Only countries care.
  let search = FixtureSearch(club: some(team), withNationalTeam: some(true))
  var date = game.today.get
  while true:
    let found = search.findNext(date, forward, none(int), game, fixturesOn)
    if found.fixture.isNone: break
    if not found.fixture.get.isPlayed and opponent in found.fixture.get.teams: return true
    if found.date.isEndOfSeason: break
    date = found.date.dayAfter
  false

func wantsFriendly*(game: Game; team, opponent: ClubId; isAway: bool; date: Date;
                    fixturesOn: FixturesOn): bool =
  ## Would a team that the computer leads play a friendly match against another? Not if that is much
  ## worse, or has called off friendly matches before. Else it depends on the day.
  var difference = game.clubs[team].standing - game.clubs[opponent].standing
  if isAway: difference += homeAdvantage
  if game.willMeetAnyway(team, opponent, fixturesOn): return false
  difference += perCancelledFriendly * max(0, game.clubs[opponent].cancelledFriendlies - 1)
  if difference > mostDifference: return false
  let choosiness = max((difference + 60) div 10, 1)
  let mood = (ord(date.weekday) + 1) * date.day
  game.clubs[team].personality mod choosiness == mood mod choosiness

func findFriendlyCompetition*(game: Game; teams: array[MatchSide, ClubId]): CompetitionId =
  ## The competition that a friendly match of two teams belongs to.
  let (home, away) = (teams[homeSide], teams[awaySide])
  if game.isNational(home):
    let kind = if game.clubs[home].isUnder21: under21Matches else: internationalFriendlies
    return game.famous[kind]
  if game.clubs[home].nation == game.clubs[away].nation:
    for league in game.leagues:
      if league.isPlayed and game.clubs[home].nation == some(league.nations[0]):
        return league.friendlies
  game.famous[foreignFriendlies]
