## The bids of the computer's clubs, and how they answer the bids of others.

import ../[amounts, random, teams]
import hindrances, joining, market, selling, shortlists, worth

type DecideBid* = proc (market: var Market; place: BidPlace; random: var Random)
    {.noSideEffect, gcsafe.}
  ## Lets people answer a bid, or tells them how a club has answered it. A bid that was answered has
  ## an `answer`.

const
  mostDeals = 200 ## in the whole game: with so many the computer's clubs begin no other
  percent = 0.01
  kindOfOffer: array[TransferStatus, TransferKind] = [
    undecided: unlisted, forSale: listed, wantsToGo: onRequest, forLoan: onLoan,
    released: withoutFee, keptByClub: contractEnding]
    ## How a player would move, by what is written about him.

func asked*(player: Player): WorthOf =
  ## What of his worth a club has to pay: without a contract he brings less.
  if player.isContractOver: freeOnContractEnd else: WorthOf.asked

func openDeal(market: Market; id: PlayerId; club: ClubId; random: var Random): Deal =
  ## A deal without a bid. The clubs and the player think longer the more he is worth.
  const (worthOfDay, mostExtraDays) = (1e6, 5.0)
  let worth = market.estimateWorth(id, freeOnContractEnd, some(club), random)
  let extraDays = int(min(worth / worthOfDay, mostExtraDays))
  result = Deal(player: id)
  result.waits[clubDecides] = 1 + random.below(3)
  result.waits[playerDecides] = 1 + random.below(extraDays + 1)
  result.waits[playerSigns] = 1 + random.below(extraDays div 2 + 1)

func namePrice(market: Market; id: PlayerId; buyer: ClubId; random: var Random): float =
  ## What a club offers at first: what the club of the player takes him to be worth, or itself if
  ## that is less, and still less if he has no contract or people have to decide.
  template player: untyped = market.game.players[id]
  let seller = player.club.get
  result = market.estimateWorth(id, player.asked, some(seller), random)
  result = min(result, market.estimateWorth(id, player.asked, some(buyer), random))
  if player.isContractOver: result *= float(65 + random.below(20)) * percent
  elif market[seller].isLedByHuman: result *= float(80 + random.below(20)) * percent
  result = roundDown(result)

func raisePrice(player: Player; deal: Deal; price: float): float =
  ## Offer more than what was refused before, and no less than the others.
  const (sixth, fifth) = (6.0, 0.2) # together a fifth more
  result = price
  if price <= player.refusedOffer: result = roundDown(player.refusedOffer * sixth * fifth)
  result = max(result, deal.highestBid)

func canExchange(market: var Market; place: BidPlace; wish: ShortlistPlace;
                 random: var Random): bool =
  ## Can a player whom the other club would like be a part of the price?
  template bid: untyped = market.deals[place.deal].bids[place.bid]
  let (id, buyer) = (wish.player.get, bid.club)
  let seller = market.player(market.deals[place.deal].player).club.get
  market.player(id).club == some(buyer) and
    market.findRefusal(Enquiry(player: id, buyer: seller), random).isNone and
    market.findReluctance(Invitation(player: id, buyer: seller, isDesperate: true)).isNone and
    market.findHindrance(Approach(player: id, buyer: seller, replaces: wish.insteadOf)) ==
      nothingHinders and
    market.estimateWorth(id, WorthOf.asked, some(buyer), random) + bid.exchangeWorth <= bid.value

func offerExchanges(market: var Market; place: BidPlace; random: var Random) =
  ## Pay a part of the price with players whom the other club has on its shortlist.
  template bid: untyped = market.deals[place.deal].bids[place.bid]
  let seller = market.player(market.deals[place.deal].player).club.get
  for wish in market.club(seller).shortlist:
    if bid.exchanges.len == mostExchanges: return
    if wish.player.isNone or not market.canExchange(place, wish, random): continue
    let worth = market.estimateWorth(wish.player.get, WorthOf.asked, some(bid.club), random)
    bid.exchanges.add Exchange(player: wish.player.get, replaces: wish.insteadOf, worth: worth)

func raiseBid*(market: var Market; place: BidPlace; random: var Random): bool =
  ## Let a computer's club offer so much that its bid can be accepted, and see what part of that it
  ## can pay with players. False if he is not worth it to the club.
  const (forTheTeam, forLater) = (3.0, 2.0) # halves of what he is worth
  template deal: untyped = market.deals[place.deal]
  template bid: untyped = deal.bids[place.bid]
  template player: untyped = market.game.players[deal.player]
  if bid.kind in {onLoan, withoutFee}: return true
  if not player.isContractOver: bid.value = player.raisePrice(deal, bid.value)
  let halves = if bid.eleven == 1: forTheTeam else: forLater
  let worth = market.estimateWorth(deal.player, freeOnContractEnd, some(bid.club), random)
  result = worth * halves * 0.5 >= bid.value
  if result: market.offerExchanges(place, random)

func judgeBid(market: var Market; place: BidPlace; moment: BidMoment;
              random: var Random): BidAnswer =
  ## Whether a computer's club takes a bid as it is.
  const (tooLittle, enough, half, tenth) = (8.0, 3.0, 0.5, 0.1) # tenths and halves of his worth
  let deal = market.deals[place.deal]
  let bid = deal.bids[place.bid]
  template player: untyped = market.game.players[deal.player]
  if bid.kind in {onLoan, withoutFee} or market.club(bid.club).reserves == player.club:
    return accepted
  let worth = market.estimateWorth(deal.player, WorthOf.asked, some(bid.club), random)
  if worth == 0: return accepted
  # The original asks this too, but makes nothing of the answer. It can draw a random number.
  discard market.findRefusal(Enquiry(player: deal.player, buyer: bid.club), random)
  if bid.value < deal.highestBid or bid.value <= player.refusedOffer: return refused
  case moment
  of newBid, changedBid:
    if bid.value < worth * tooLittle * tenth: refused
    elif bid.value >= worth * enough * half: accepted
    else: considered
  of lastChance:
    if float(80 + random.below(20)) * worth * percent <= bid.value: accepted else: refused

func answerBid*(market: var Market; place: BidPlace; moment: BidMoment; random: var Random) =
  ## Let a computer's club decide about a bid. It cannot refuse for a player who may go anyway, and
  ## it remembers what it has refused.
  template bid: untyped = market.deals[place.deal].bids[place.bid]
  template player: untyped = market.game.players[market.deals[place.deal].player]
  var answer = market.judgeBid(place, moment, random)
  bid.isForced = answer == refused and bid.kind != onLoan and
                 (player.isContractOver or market.isReleasedFor(player, bid.club))
  if bid.isForced: answer = accepted
  bid.answer = some(answer)
  if answer == refused: player.refusedOffer = max(player.refusedOffer, bid.value)

func concernsHuman(market: Market; deal: Deal): bool =
  ## Does a person have to hear of what happens?
  template player: untyped = market.game.players[deal.player]
  let club = player.club.get
  market.game.isWantedByHuman(deal) or market[club].isLedByHuman or
    market.game.isReservesOfHuman(club) or
    player.isOnLoan and market[player.loanClub.get].isLedByHuman

func placeBid(market: var Market; place: BidPlace; decide: DecideBid; random: var Random): bool =
  ## Work out a bid and let it be answered. Returns whether the talks go on.
  template deal: untyped = market.deals[place.deal]
  template bid: untyped = deal.bids[place.bid]
  if bid.kind notin {onLoan, withoutFee}:
    bid.value = market.namePrice(deal.player, bid.club, random)
    if not market.raiseBid(place, random): return false
  if market.concernsHuman(deal): market.decide(place, random)
  else: market.answerBid(place, newBid, random)
  bid.answer != some(refused)

func isForPerson*(market: Market; place: BidPlace): bool =
  ## Does a person decide about a bid, or the computer?
  let seller = market.player(market.deals[place.deal].player).club.get
  market[seller].isLedByHuman or market.game.isReservesOfHuman(seller)

func makeBid*(market: var Market; club: ClubId; wish: ShortlistPlace; decide: DecideBid;
              random: var Random): bool =
  ## Let a computer's club bid for a player from its shortlist, where he does not stay. Returns
  ## whether the talks go on.
  let id = wish.player.get
  var number = market.deals.findDeal(id)
  if number.isNone and market.deals.len < mostDeals:
    market.deals.add market.openDeal(id, club, random)
    number = some(market.deals.high)
  result = false
  if number.isSome and market.deals[number.get].stage == clubDecides and
      market.deals[number.get].bids.len < mostBids:
    let kind = kindOfOffer[market.player(id).transferStatus]
    let place = BidPlace(deal: number.get, bid: market.deals[number.get].bids.len)
    market.deals[number.get].bids.add Bid(club: club, date: market.today, kind: kind,
                                          replaces: wish.insteadOf, eleven: wish.importance)
    result = market.placeBid(place, decide, random)
    if not result:
      market.deals[place.deal].bids[place.bid].state = dropped
      discard market.deals.dropFinishedBids(place.deal)
  market.game.takeOffShortlist(club, id)
