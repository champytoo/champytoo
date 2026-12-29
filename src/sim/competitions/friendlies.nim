## Friendly matches of clubs and of countries.

import std/options
import ../[games, random, teams]
import ../countries/tournaments
import cup_plans, fixtures

# --- Friendlies ---
# When friendly matches can be, and whether another team wants to play one.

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

# --- National friendlies ---
# Whom a country plays in friendly matches, which are arranged for a whole season on its first day.

type
  FriendlySearch* = object
    ## A country looks for somebody to play against.
    team*: ClubId
    date*: Date
    met*: seq[ClubId] ## the opponents that it has this season already
    awayMatches*: int
  FriendlyOffer = object
    opponent*: ClubId
    isAtHome*: bool

const
  friendlyRounds* = @[
    internationalDay(20, 8), internationalDay(6, 9), internationalDay(11, 10),
    internationalDay(15, 11), internationalDay(13, 12), internationalDay(24, 3),
    internationalDay(24, 4), internationalDay(1, 6), internationalDay(5, 6),
    internationalDay(8, 6)]
  firstYear = 1997 ## In later ones, nobody plays in August.
  leastStanding = 120 ## of those who look for opponents without a league that is played
  most = 200 ## the standing that any country is content with
  mostAwayMatches = 4 ## in a row, more or less

func isWithoutFriendlies*(round, season: int): bool =
  ## Is a day not used in a season? In December nobody plays if there is no tournament in summer,
  ## and else nobody on the last day before it.
  const (summer, december, last) = (0, 4, 9)
  let isBeforeTournament = season.inFourYears in {withEuropeanChampionship, withWorldCup}
  round == (if isBeforeTournament: last else: december) or round == summer and season > firstYear

func hasFriendlies*(game: Game; team: ClubId): bool = game.isNational(team) and
    not game.clubs[team].isUnder21
  ## Is it the first team of a country?

func isImportant*(game: Game; team: ClubId): bool = game.isBritish(team) or game.isPlayed(team)
  ## Does it choose its opponents before the others?

func isGoodEnough*(game: Game; team: ClubId): bool =
  ## Does a country with fewer friends of football look for opponents too?
  game.isReal(team) and game.clubs[team].standing > leastStanding

func rate(club: Club): int = (club.developed - 1) * 30 + club.standing

func isWorthIt(club, opponent: Club; isAtHome: bool; random: var Random): bool =
  ## A country that is far ahead in other things needs a good opponent to travel.
  if opponent.developed <= 1: return true
  let luck = random.upTo(56 - 16 * opponent.developed)
  opponent.standing >= most - luck or isAtHome or club.developed != 1

func findOffer*(game: Game; search: FriendlySearch; fixturesOn: FixturesOn;
                leagueDays: LeagueDays; random: var Random;
                mixesUpHosts = false): Option[FriendlyOffer] =
  ## The best opponent that has nothing against it. The original makes two mistakes, which stay if
  ## `mixesUpHosts`: it asks each opponent as if the match were on the other's ground. And the last
  ## one that it looks at decides where the match is, not the one that it takes.
  template team: untyped = game.clubs[search.team]
  let looksInEurope = random.below(3) > 0
  var best: Option[FriendlyOffer]
  var isLastAtHome = false
  for id, club in game.clubs:
    if not game.hasFriendlies(id) or not game.isReal(id) or game.isLedByHuman(id) or
        id in search.met or id == search.team or
        (club.continent == some(europe)) != looksInEurope or
        not game.canPlayFriendly(id, search.date, fixturesOn, leagueDays): continue
    let isAtHome = team.rate > club.rate and random.below(8) > 0 or
      search.awayMatches > mostAwayMatches
    isLastAtHome = isAtHome
    if not game.wantsFriendly(id, search.team, isAway = isAtHome != mixesUpHosts,
                              search.date, fixturesOn):
      continue
    if best.isSome and club.standing <= game.clubs[best.get.opponent].standing: continue
    if team.isWorthIt(club, isAtHome, random):
      best = some(FriendlyOffer(opponent: id, isAtHome: isAtHome))
  result = best
  if result.isSome and mixesUpHosts: result.get.isAtHome = isLastAtHome
