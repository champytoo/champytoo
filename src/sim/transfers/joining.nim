## Whether a player would go to another club.

import ../teams
import market

type
  Reluctance* = enum
    ## Why a player does not want to go to a club.
    footballIsPoor ## in the country of that club, he says, while he can choose freely
    isTooGood, isHappyWhereHeIs
  Invitation* = object
    ## A club would like to have a player.
    player*: PlayerId
    buyer*: ClubId
    bonus*: int ## something else that speaks for the club
    isLoan*: bool
    isDesperate*: bool ## he looks at it as if he were for sale
    countsSettled*: bool ## he thinks of how much he plays now

const downhill = 7 ## what each division further down takes from a club

func comfort(market: Market; id: PlayerId; buyer: ClubId): int =
  ## What keeps a player at his club besides its standing. The older ones do not leave a league that
  ## is played for a small one.
  const famous = 150
  template player: untyped = market.game.players[id]
  let club = player.club.get
  template isKnownPlace(id: ClubId): bool =
    market[id].isPlayed or market.game.isBritish(market[id].country)
  result = (player.morale - 10) div 2 + market.game.liking(id, club) - downhill * market[club].tier
  if player.reputation < famous and isKnownPlace(club) and not isKnownPlace(buyer):
    result += 98 - 3 * market.age(player)

func judgeManager(market: Market; player: Player; buyer: ClubId): int =
  ## What the name of a manager is worth to a player.
  let id = market.club(buyer).manager
  if id.isNone: return 0
  let manager = market.game.managers[id.get]
  let pride = clamp((player.reputation - market[buyer].pull) div 10 + 5, 0, 10)
  max(0, manager.reputation div 2 - 75) - manager.grudges * pride div 10

func judgeCountry(market: Market; id: PlayerId; buyer: ClubId; isLoan: bool): int =
  ## What a player thinks of the country of a club. Hardly anybody goes to another part of the world
  ## unless the club is great.
  template player: untyped = market.game.players[id]
  let (club, country) = (market[player.club.get], market[buyer].country)
  result = 0
  if country != player.nation:
    let home = if club.isReal: club.country else: player.nation
    result = 50 * (market.country(home).developed - market.country(country).developed)
  let attraction = player.aging mod 75 + market[buyer].fairPull - 25 - 20 * market[buyer].tier
  if market.game.isFromElsewhere(buyer, player) and
      market.club(market.countryOfPlay(player)).region != market[buyer].region:
    result -= (180 - min(180, attraction)) * (if isLoan: 2 else: 1)

func judge(market: Market; invitation: Invitation): int =
  ## What speaks for a club besides its standing.
  let (id, buyer) = (invitation.player, invitation.buyer)
  template player: untyped = market.game.players[id]
  market.game.liking(id, buyer) + market.homesickness(player, buyer) + 30 - player.level div 5 +
    invitation.bonus - downhill * market[buyer].tier + market.judgeManager(player, buyer) +
    market.judgeCountry(id, buyer, invitation.isLoan)

func findReluctance*(market: Market; invitation: Invitation): Option[Reluctance] =
  ## Why a player does not want to go to a club, if so.
  const (goodFootball, mostTooGood) = (8, 50)
  template player: untyped = market.game.players[invitation.player]
  let (club, buyer) = (player.club.get, invitation.buyer)
  if market.areTied(club, buyer): return none(Reluctance)
  let country = market[buyer].country
  if player.transferStatus == released and player.nation != country and
      market.country(country).leagueStandard < goodFootball:
    return some(footballIsPoor)
  var charm = market.judge(invitation)
  if player.transferStatus in {forSale, wantsToGo, forLoan, released} or invitation.isDesperate:
    if player.level - market[buyer].fairPull - charm > mostTooGood: return some(isTooGood)
  else:
    if invitation.countsSettled: charm += 30 - 2 * player.settled div 5
    if market[buyer].pull + charm <
        market[club].pull + market.comfort(invitation.player, buyer):
      return some(isHappyWhereHeIs)
  none(Reluctance)
