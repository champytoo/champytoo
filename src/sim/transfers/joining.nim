## Who wants a transfer and who allows it: the players, and the clubs that they are with.

import ../[random, teams]
import ../players/reports
import market, worth

# --- Joining ---
# Whether a player would go to another club.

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
  ## What keeps a player at his club besides its standing. Unless he is famous, he does not like to
  ## leave a league that is played for a small one. The younger he is, the more he minds.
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
  const greatest = 180 ## a club that attracts him so much can be anywhere
  template player: untyped = market.game.players[id]
  let (club, country) = (market[player.club.get], market[buyer].country)
  result = 0
  if country != player.nation:
    let home = if club.isReal: club.country else: player.nation
    result = 50 * (market.country(home).developed - market.country(country).developed)
  let attraction = player.aging mod 75 + market[buyer].fairPull - 25 - 20 * market[buyer].tier
  if market.game.isFromElsewhere(buyer, player) and
      market.club(market.countryOfPlay(player)).region != market[buyer].region:
    result -= (greatest - min(greatest, attraction)) * (if isLoan: 2 else: 1)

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

# --- Selling ---
# Whether a club lets another one have a player.

const fewestKeepers* = 2 ## that a club has to keep

type
  Refusal* = enum
    ## Why a club does not even talk about a player.
    isPlayerManager, isNotForSale, wantedByRivals, arrivedLately, lacksKeepers, lacksPlayers,
    isNotForLoan
  Enquiry* = object
    ## A club asks for a player of another one.
    player*: PlayerId
    buyer*: ClubId
    isLoan*: bool
    price*: float ## that is offered; if he is worth more, that counts
  Seller = object
    ## The club that is asked, and what makes it easy or hard to convince.
    id: ClubId
    isBound: bool ## no contract that is over or has a clause for such a buyer lets the player go
    isHuman: bool ## people decide for themselves
    isOffering: bool ## it wants to sell him, or to lend him out

func isFreeAfterSeason(market: Market; player: Player): bool =
  ## Is this the summer in which his contract ends, and are all matches of his club over?
  const april = 4
  let today = market.today
  player.contractEnds.isSome and player.contractEnds.get.year == today.year and
    today.month > april and today.year > market.game.season and
    not market.playsAgain(player.club.get)

func isKept(market: Market; player: Player): bool =
  ## Has his club said that nobody gets him before the last month of his contract?
  const june = 6
  player.transferStatus == keptByClub and market.today.monthsUntil(
    Date(year: player.contractEnds.get(longAgo).year, month: june, day: 1)) > 1

func isRivalry(market: Market; player: Player; seller, buyer: ClubId): bool =
  ## Would a good player go to a rival of the same division?
  player.transferStatus != forSale and market.areRivals(seller, buyer) and
    market[seller].tier == market[buyer].tier and market[seller].standing <= player.level

func findShortage(market: Market; player: Player; seller: ClubId): Option[Refusal] =
  ## What a club would lack without him.
  const settlingMonths = 18
  template game: untyped = market.game
  template club: untyped = game.clubs[seller]
  let joined = player.joined.get(longAgo)
  if seller notin [game.freeTransfer.get, game.schoolboy.get, game.minorTeam.get] and
      joined.monthsUntil(market.today) <= settlingMonths:
    return some(arrivedLately)
  if player.isGoalkeeper and market.countKeepers(seller) <= fewestKeepers: return some(lacksKeepers)
  if market[seller].isPlayed and market[seller].tier == 0 and
      club.squadSize <= game.competitions[club.division.get].leastSquad:
    return some(lacksPlayers)
  none(Refusal)

func isWorthKeeping(market: var Market; id: PlayerId; seller: ClubId; price: float;
                    random: var Random): bool =
  ## Does a club want to keep a player who is not listed, and can it? If he complains, half the
  ## price is enough to change its mind.
  const (important, veryPromising) = (85, 20)
  template player: untyped = market.game.players[id]
  if player.settled < important and
      player.potential - market[seller].fairStanding < veryPromising:
    return false
  let times = if market.findComplaint(id, random).isSome: 2.0 else: 1.0
  times * price < market[seller].funds

func findRefusal*(market: var Market; enquiry: Enquiry; random: var Random): Option[Refusal] =
  ## Why the club of a player does not let another one have him, if so.
  template player: untyped = market.game.players[enquiry.player]
  let id = player.club.get
  let isLoan = enquiry.isLoan
  if market.areTied(id, enquiry.buyer) or not market[id].isReal and not isLoan or
      not player.hasWorkPermit:
    return none(Refusal)
  if market.isPlayerManager(player, id): return some(isPlayerManager)
  let seller = Seller(id: id, isHuman: market[id].isLedByHuman,
                      isBound: not player.isContractOver and
                               not market.isReleasedFor(player, enquiry.buyer),
                      isOffering: player.transferStatus in {forSale, wantsToGo, forLoan})
  if seller.isBound and market.isKept(player): return some(isNotForSale)
  if market.isFreeAfterSeason(player): return none(Refusal)
  if seller.isBound and not seller.isHuman and market.isRivalry(player, id, enquiry.buyer):
    return some(wantedByRivals)
  if isLoan and (not market[id].isReal or player.transferStatus != forLoan and not seller.isHuman):
    return some(isNotForLoan)
  let price = max(enquiry.price, market.estimateWorth(enquiry.player, asked, some(enquiry.buyer),
                                                      random))
  if not seller.isBound or seller.isHuman: return none(Refusal)
  if not seller.isOffering and (isLoan or market[id].funds > price):
    result = market.findShortage(player, id)
  if result.isNone and not isLoan and player.transferStatus notin {forSale, wantsToGo} and
      market.isWorthKeeping(enquiry.player, id, price, random):
    result = some(isNotForSale)

# --- Wishes ---
# Players who ask to leave their clubs, or to stay after all.

const
  monthLength = 30
  displeased = -10
  pleased = 5
  mostGrudges = 25
  # How much money keeps a club from selling, at each number of divisions above it.
  enoughMoney = [10_000_000.0, 3_000_000, 500_000, 250_000]

func canAsk(market: Market; player: Player): bool =
  ## Is it a day on which he would ask? He does not in the last year of his contract, as he can go
  ## when it is over.
  let hasTime = player.isContractOver or player.contractEnds.isNone or
                player.contractEnds.get.year != market.today.year
  hasTime and not player.isOnLoan and player.transferStatus in {undecided, forLoan, keptByClub} and
    player.schedule mod monthLength == market.game.daysPlayed mod monthLength

func bearGrudge(market: var Market; player: Player; random: var Random) =
  ## A manager who lets somebody sit on the bench gets a bad name for it.
  let id = market.club(player.club.get).manager
  if id.isNone: return
  template manager: untyped = market.game.managers[id.get]
  manager.grudges = min(mostGrudges, manager.grudges + random.below(5))

func isPoor(market: Market; id: PlayerId; random: var Random): bool =
  ## Would the money for him do his club good?
  const share = 0.05 # for each point of the standard, which is 20 at most
  let club = market.player(id).club.get
  let worth = market.estimateWorth(id, asked, none(ClubId), random)
  let standard = float(market.country(market[club].country).leagueStandard)
  let enough = enoughMoney[market[club].tier] * standard * share
  market[club].funds < worth and market[club].funds < enough

func isLetGo(market: Market; id: PlayerId; random: var Random): bool =
  ## Does a club of the computer do what he wants? It gives up those who play little, if it does
  ## well without them.
  template player: untyped = market.game.players[id]
  if player.isContractOver or market.isPoor(id, random): return true
  let needed = market.club(player.club.get).recentForm div 2 + 25 + random.below(10)
  player.settled < needed - random.below(10)

func askToLeave(market: var Market; id: PlayerId; complaint: Complaint;
                random: var Random): Outcome =
  template player: untyped = market.game.players[id]
  let club = player.club.get
  result = Outcome()
  if complaint == wantsToPlay: market.bearGrudge(player, random)
  if market[club].isLedByHuman:
    result = reports(if player.isContractOver: hasToBeListed else: asksToLeave, id, club)
    result.report.get.complaint = complaint
    if player.isContractOver: player.transferStatus = wantsToGo
  elif market.isLetGo(id, random): player.transferStatus = wantsToGo
  else: market.changeMorale(id, displeased, random)

func passWishDay*(market: var Market; id: PlayerId; random: var Random): Outcome =
  ## Let a player think about his club.
  const timesUnhappier = 2 ## that he keeps quiet on one day, as in the original
  template player: untyped = market.game.players[id]
  let before = random
  var thought = market.think(id, random)
  if thought.complaint.isSome and not thought.isQuiet and market.canAsk(player):
    return market.askToLeave(id, thought.complaint.get, random)
  if changedByLooking in market.kept: # he thinks again, which without chance leads to the same
    if random != before: thought = market.think(id, random)
  elif thought.isQuiet:
    for _ in 1 .. timesUnhappier: market.bearSilently(id, random)
  if thought.complaint.isSome or player.transferStatus != wantsToGo or player.isOnLoan: return
  player.transferStatus = undecided
  market.changeMorale(id, pleased, random)
  let club = player.club.get
  if market[club].isLedByHuman: wantsToStay.reports(id, club) else: Outcome()

func answer*(id: PlayerId; club: ClubId; isAllowed: bool): Outcome =
  ## What a person says to somebody who has asked to leave.
  result = reports(if isAllowed: isListed else: isToldToStay, id, club)
  result.aftermath = if isAllowed: accepts else: refuses

func takeAnswer*(market: var Market; id: PlayerId; isAllowed: bool; random: var Random) =
  ## And how the player takes it.
  if isAllowed: market.game.players[id].transferStatus = wantsToGo
  market.changeMorale(id, if isAllowed: pleased else: displeased, random)
