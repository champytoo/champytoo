## The transfer market: what its rules ask of clubs and players again and again.
##
## The answers that depend on one club alone are worked out once, when the market opens. So after a
## change to a club it has to be looked at again.

import ../[bugs, games, random, teams]
import ../clubs/[finances, neighbors]
import ../competitions/[competition_ranks, fixtures]
import ../players/morale
import deals

export bugs, deals, neighbors, games, morale

type
  Business = object
    ## A club as others on the market see it.
    isReal*, isPlayed*, isLedByHuman*: bool
    tier*: int ## how many divisions are above it; 3 for those below all that are played
    standing*: int
    fairStanding*: int ## the same without the extremes, from 30 to 170
    pull*: int ## what makes players want to go there: its standing and its money, from 1 to 200
    fairPull*: int ## the same from 30 to 170
    funds*: float
    region*: int ## the part of the world that it is in
    country*: Option[ClubId]
  Market* = object
    game*: Game
    deals*: seq[Deal] ## the talks about players that are going on
    kept*: set[Bug] ## of the original that stay
    businesses: List[ClubId, Business]
    fixturesOn: FixturesOn
    nowhere: Club ## stands for the country of a team that has none

const
  fairest = 30 .. 170

func assess(game: Game; id: ClubId): Business =
  template club: untyped = game.clubs[id]
  let known = club.squadQuality div 2 + 5 * (club.reputation + club.extraReputation)
  let withMoney = known + club.wealth
  Business(isReal: game.isReal(id), isPlayed: game.isPlayed(id),
           isLedByHuman: game.isLedByHuman(id), tier: game.findTier(id), standing: club.standing,
           fairStanding: club.standing(fairest.a, fairest.b),
           pull: clamp(withMoney, 1, 200), fairPull: clamp(withMoney, fairest.a, fairest.b),
           funds: club.countFunds, country: club.nation,
           region: (if club.nation.isSome: game.clubs[club.nation.get].region else: 0))

func findPull*(game: Game; id: ClubId): int = game.assess(id).pull
  ## What makes players want to go to a club, for those who have no market.

func lookAgain*(market: var Market; id: ClubId) =
  ## A club has changed.
  market.businesses[id] = market.game.assess(id)

func lookAgain*(market: var Market) =
  ## Anything has changed.
  market.businesses.items.setLen(market.game.clubs.len)
  for id in market.game.clubs.ids: market.lookAgain(id)

func openMarket*(game: sink Game; fixturesOn: FixturesOn; kept: set[Bug] = {}): Market =
  ## Everybody in a game as they are now. The matches of each day have to be known too.
  result.game = game
  result.fixturesOn = fixturesOn
  result.kept = kept
  result.lookAgain

func `[]`*(market: Market; id: ClubId): lent Business = market.businesses[id]

func player*(market: Market; id: PlayerId): lent Player = market.game.players[id]

func club*(market: Market; id: ClubId): lent Club = market.game.clubs[id]

func country*(market: Market; id: Option[ClubId]): lent Club =
  ## A country, or none: there everything is 0. (Nim gets `lent` wrong if this is one expression.)
  if id.isNone: return market.nowhere
  market.game.clubs[id.get]

func today*(market: Market): Date = market.game.today.get

func age*(market: Market; player: Player): int = player.age(market.today)

func isEnglishOrScottish*(market: Market; country: Option[ClubId]): bool =
  ## Is it one of the two whose authorities have rules of their own for transfers?
  country.isSome and country in [market.game.specialNations[theEnglish],
                                 market.game.specialNations[theScots]]

func countryOfPlay*(market: Market; player: Player): ClubId =
  ## Where he plays, or where he is from while he has no real club. That of somebody who is made up
  ## for a match between countries is a national team.
  let club = player.club.get
  if club in market.game.standIns: player.nation.get else: market[club].country.get(club)

func areTied*(market: Market; one, other: ClubId): bool =
  ## Is one of them the reserve team of the other?
  market.game.areTied(one, other)

func isPlayerManager*(market: Market; player: Player; club: ClubId): bool =
  ## Does he manage the club himself?
  player.manager.isSome and market.game.managers[player.manager.get].club == some(club)

func areRivals*(market: Market; one, other: ClubId): bool =
  ## Are they from the same town, or well known to hate each other?
  for rivals in market.game.greatRivals:
    if one in rivals and other in rivals: return true
  market[one].country == market[other].country and
    market.club(one).town == market.club(other).town

func homesickness*(market: Market; player: Player; club: ClubId): int =
  ## How much he minds, below 0, that a club is far from his own. Some do not mind at all.
  let distance = market.club(player.club.get).findDistance(market.club(club))
  if distance.isNone: 0 else: -(player.aging mod 100) * distance.get div 1000

func isReleasedFor*(market: Market; player: Player; buyer: ClubId): bool =
  ## Does his contract let him go to this club, because it is so much bigger? In its first year it
  ## does not, unless there is an `earlyRelease`.
  const muchBetter = 25
  if player.isContractOver or bigClubRelease notin player.clauses: return false
  if player.joined.isSome and player.joined.get.yearsUntil(market.today) < 1 and
      earlyRelease notin market.kept: return false
  let (one, other) = (market[buyer], market[player.club.get])
  (one.tier + 1 < other.tier or one.tier == 0) and one.standing - other.standing >= muchBetter

func asksForLoan*(market: Market; player: Player; buyer: ClubId): bool =
  ## Would a computer's club only borrow him, as his own one wants to lend him out? If his contract
  ## lets him go there, it buys him. The original forgets that.
  player.transferStatus == forLoan and
    (loanBlocksClause in market.kept or not market.isReleasedFor(player, buyer))

func countKeepers*(market: Market; club: ClubId): int =
  ## How many true goalkeepers a club has.
  template team: untyped = market.game.clubs[club]
  result = 0
  for i in 0 ..< team.squadSize:
    if market.player(team.squad[i].get).isGoalkeeper: inc result

func playsAgain*(market: Market; club: ClubId): bool =
  ## Does the club have a match before the season ends?
  let search = FixtureSearch(club: some(club))
  search.findNext(market.today, forward, none(int), market.game, market.fixturesOn).fixture.isSome

func hasFreeTransfers*(market: Market; country: Option[ClubId]): bool =
  ## Can players there go for nothing when their contracts end? It is so in the European Union.
  country.isSome and
    (market.game.isBritish(country) or market.club(country.get).isInEuropeanUnion)

func changeMorale*(market: var Market; id: PlayerId; change: int; random: var Random) =
  ## Something makes a player happier, or below 0 less happy.
  template player: untyped = market.game.players[id]
  player.changeMorale(change, market.age(player), market.game.motivationFor(player.club.get),
                      random)
