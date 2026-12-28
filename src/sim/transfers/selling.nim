## Whether a club lets another one have a player.

import ../random
import ../players/complaints
import market, worth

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
    Date(year: player.contractEnds.get(Date(year: 1900)).year, month: june, day: 1)) > 1

func isRivalry(market: Market; player: Player; seller, buyer: ClubId): bool =
  ## Would a good player go to a rival of the same division?
  player.transferStatus != forSale and market.areRivals(seller, buyer) and
    market[seller].tier == market[buyer].tier and market[seller].standing <= player.level

func findShortage(market: Market; player: Player; seller: ClubId): Option[Refusal] =
  ## What a club would lack without him.
  const (settlingMonths, fewestKeepers) = (18, 2)
  template game: untyped = market.game
  template club: untyped = game.clubs[seller]
  let joined = player.joined.get(Date(year: 1900))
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
  ## Does a club want to keep a player who is not listed, and can it? The price that would change
  ## its mind is twice as high if he does complain, as in the original.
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
