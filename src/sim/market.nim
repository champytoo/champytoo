## The transfer market: what its rules ask of clubs and players again and again.
##
## The answers that depend on one club alone are worked out once, when the market opens. So after a
## change to a club it has to be looked at again.

import std/math
import finances, fixtures, games, teams
export games

type
  Business* = object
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
    businesses: List[ClubId, Business]
    towns: seq[string] ## of all clubs
    fixturesOn: FixturesOn
    nowhere: Club ## stands for the country of a team that has none

const
  belowAll = 3
  fairest = 30 .. 170
  distanceScale = (975.0, 0.01)

func isBelowDivisions(game: Game; id: ClubId): bool =
  ## Is it a club below the divisions of a country that are played?
  let division = game.clubs[id].division
  for league in game.leagues:
    if league.isPlayed and division == some(league.lowerDivision): return true

func findTier(game: Game; id: ClubId): int =
  if game.isBelowDivisions(id): return belowAll
  var division = game.clubs[id].division
  while division.isSome:
    division = game.competitions[division.get].divisionAbove
    if division.isSome: inc result

func assess(game: Game; id: ClubId): Business =
  let club = game.clubs[id]
  let known = club.squadQuality div 2 + 5 * (club.reputation + club.extraReputation)
  let withMoney = known + club.wealth(game.priceLevel)
  Business(isReal: game.isReal(id), isPlayed: game.isPlayed(id),
           isLedByHuman: game.isLedByHuman(id), tier: game.findTier(id), standing: club.standing,
           fairStanding: clamp(known, fairest.a, fairest.b),
           pull: clamp(withMoney, 1, 200), fairPull: clamp(withMoney, fairest.a, fairest.b),
           funds: club.countFunds, country: club.nation,
           region: (if club.nation.isSome: game.clubs[club.nation.get].region else: 0))

func lookAgain*(market: var Market; id: ClubId) =
  ## A club has changed.
  market.businesses[id] = market.game.assess(id)

func lookAgain*(market: var Market) =
  ## Anything has changed.
  market.businesses.items.setLen(market.game.clubs.len)
  for id in market.game.clubs.ids: market.lookAgain(id)

func openMarket*(game: sink Game; towns: sink seq[string]; fixturesOn: FixturesOn): Market =
  ## Everybody in a game as they are now. The towns of all clubs have to be known too, and the
  ## matches of each day.
  result.game = game
  result.towns = towns
  result.fixturesOn = fixturesOn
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

func isBritish*(game: Game; country: Option[ClubId]): bool =
  ## Is it one of those that the rules treat as one, with Ireland?
  country.isSome and
    (country.get in game.leagues[england].nations or country.get in game.leagues[scotland].nations)

func countryOfPlay*(market: Market; player: Player): ClubId =
  ## Where he plays, or where he is from while he has no real club.
  let club = player.club.get
  if club in market.game.standIns: player.nation.get else: market[club].country.get

func areTied*(market: Market; one, other: ClubId): bool =
  ## Is one of them the reserve team of the other?
  market.club(one).reserves == some(other) or market.club(other).reserves == some(one)

func isPlayerManager*(market: Market; player: Player; club: ClubId): bool =
  ## Does he manage the club himself?
  player.manager.isSome and market.game.managers[player.manager.get].club == some(club)

func isFromElsewhere*(market: Market; player: Player; club: ClubId): bool =
  ## Is he from another part of the world than the club?
  market.club(player.nation.get).region != market[club].region

func areRivals*(market: Market; one, other: ClubId): bool =
  ## Are they from the same town, or well known to hate each other?
  for rivals in market.game.greatRivals:
    if one in rivals and other in rivals: return true
  market[one].country == market[other].country and
    market.towns[int(one)] == market.towns[int(other)]

func wrapToByte*(number: int): int = floorMod(number + 128, 256) - 128
  ## The original keeps some numbers in a byte, and others come out if they do not fit.

func findDistance(one, other: Club): Option[int] =
  ## How far apart two clubs are, if the map has both.
  if one.x == 0 or other.x == 0: return none(int)
  let (across, along) = (wrapToByte(one.x - other.x), wrapToByte(one.y - other.y))
  let (scale, unit) = distanceScale
  some(int(sqrt(float(across * across + along * along)) * scale * unit))

func homesickness*(market: Market; player: Player; club: ClubId): int =
  ## How much he minds, below 0, that a club is far from his own. Some do not mind at all.
  let distance = market.club(player.club.get).findDistance(market.club(club))
  if distance.isNone: 0 else: wrapToByte(-(player.aging mod 100) * distance.get div 1000)

func liking*(market: Market; id: PlayerId; club: ClubId): int =
  ## How much a player likes a club for no reason, from -39 to 20.
  const (moods, favorite) = (20, 20)
  template player: untyped = market.game.players[id]
  if market.isFromElsewhere(player, club): result = -((player.aging * int(id)) mod moods)
  if market.club(club).isNational or not market[club].isPlayed: return
  let (mood, clubMood) = (player.aging mod moods, market.club(club).whim mod moods)
  if mood == clubMood: result += favorite
  elif mood == moods - clubMood: result -= favorite

func isReleasedFor*(market: Market; player: Player; buyer: ClubId): bool =
  ## Does his contract let him go to this club, because it is so much bigger?
  const muchBetter = 25
  if player.isContractOver or bigClubRelease notin player.clauses: return false
  let (one, other) = (market[buyer], market[player.club.get])
  (one.tier + 1 < other.tier or one.tier == 0) and one.standing - other.standing >= muchBetter

func countKeepers*(market: Market; club: ClubId): int =
  ## How many true goalkeepers a club has.
  template team: untyped = market.game.clubs[club]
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
