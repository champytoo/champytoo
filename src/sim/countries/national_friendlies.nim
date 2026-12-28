## Whom a country plays in friendly matches, which are arranged for a whole season on its first day.

import std/options
import ../[games, random, teams]
import ../competitions/[cup_plans, fixtures, friendlies]
import four_years, tournaments
export friendlies

type
  FriendlySearch* = object
    ## A country looks for somebody to play against.
    team*: ClubId
    date*: Date
    met*: seq[ClubId] ## the opponents that it has this season already
    awayMatches*: int
  FriendlyOffer* = object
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
