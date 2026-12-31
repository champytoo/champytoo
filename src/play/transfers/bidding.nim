## Bids between clubs: a person makes one, decides about one, and hears the answer to one.

import std/options
import ../../sim/lists
import ../../sim/clubs/finances
import ../../ui/[bids, display, languages, names, notices, page, page_parts]
import trade
import ../../ui/bids as exchange_page

# --- Part exchange ---
# Let a person choose a player who becomes a part of the price for another one.

type Swap = object
  ## The deal in question.
  display: Display
  trade: Trade
  place: BidPlace
  deal: Deal

template game(swap: Swap): untyped = swap.trade.game

template bid(swap: Swap): untyped = swap.deal.bids[swap.place.bid]

template buyer(swap: Swap): untyped = swap.game.clubs[swap.bid.club]

func sellerId(swap: Swap): ClubId = swap.game.players[swap.deal.player].club.get

func findReplaced(swap: Swap; player: PlayerId): Option[PlayerId] =
  ## In whose place the club that sells wants a player, if it has thought of him already.
  template club: untyped = swap.game.clubs[swap.sellerId]
  let place = club.findOnShortlist(player)
  if place.isSome: club.shortlist[place.get].insteadOf else: none(PlayerId)

proc isPossible(swap: Swap; player: PlayerId; replaces = none(PlayerId)): bool =
  ## Would everybody take part?
  let (trade, seller) = (swap.trade, swap.sellerId)
  trade.askSeller(player, seller, isLoan = false).isNone and
    trade.wouldTalk(player, seller) and
    trade.findHindrance(seller, player, isLoan = false, replaces) == nothingHinders

proc isWanted(swap: Swap; player: PlayerId; side: ExchangeSide): bool =
  ## Does he belong in the list?
  case side
  of sellerWants:
    swap.game.clubs[swap.sellerId].findOnShortlist(player).isSome and
      swap.isPossible(player, swap.findReplaced(player))
  of playersAgree: swap.isPossible(player)
  of buyerOffers:
    # The buyer does not want to give more than it has offered.
    swap.isPossible(player) and
      swap.trade.askPrice(player, swap.bid.club) + swap.bid.exchangeWorth <= swap.bid.value

proc listCandidates(swap: Swap; side: ExchangeSide): seq[ExchangeCandidate] =
  ## The dearest first.
  for i in 0 ..< swap.buyer.squadSize:
    let player = swap.buyer.squad[i].get
    if swap.isWanted(player, side):
      result.add ExchangeCandidate(id: player, worth: swap.trade.askPrice(player, swap.bid.club))
  result.sortBySwapping(proc (one, other: ExchangeCandidate): bool = one.worth > other.worth)

proc add(swap: Swap; candidate: ExchangeCandidate) =
  ## Make a player a part of the price.
  let exchange = Exchange(player: candidate.id, worth: candidate.worth,
                          replaces: swap.findReplaced(candidate.id))
  swap.trade.deals[swap.place.deal].bids[swap.place.bid].exchanges.add exchange

proc choose(swap: Swap; view: ExchangeView) =
  ## Show the list until one of them is chosen, or none.
  let display = swap.display
  while true:
    display.show(exchangePage(display.lettering, swap.game, view))
    var isChoosing = false
    var number = display.ask
    while number == exchangeTarget:
      isChoosing = not isChoosing
      display.change(newChoosingPart(display.lettering, isChoosing))
      display.letPlayersOpen(not isChoosing)
      number = display.ask
    let place = number - firstExchangeTarget
    if number == doneTarget: return
    if isChoosing and place in 0 ..< view.candidates.len:
      swap.add(view.candidates[place])
      return

proc chooseExchange(display: Display; trade: Trade; place: BidPlace; side: ExchangeSide) =
  ## Add a player of the club that buys to its bid.
  trade.look
  let swap = Swap(display: display, trade: trade, place: place, deal: trade.deals[place.deal])
  let host = if side == buyerOffers: swap.sellerId else: swap.bid.club
  if swap.bid.exchanges.len >= mostExchanges:
    display.tell(Message(team: host, title: tr"Maximum Players",
                         text: tr("A maximum of {number} players may be offered in a part " &
                                  "exchange deal.", number = mostExchanges)))
    return
  var view = ExchangeView(side: side, buyer: swap.bid.club, seller: swap.sellerId,
                          namesWrongClub: wrongExchangeClub in trade.kept)
  view.candidates = swap.listCandidates(side)
  if view.candidates.len > 0: swap.choose(view)
  else:
    display.tell(Message(team: view.leader, title: tr"Part Exchange",
                         text: swap.game.describeNobody(view)))

# --- Bidding ---
# Let a person choose what their club offers for a player.

const
  cashStep = 1000.0
  mostCash = 50_000_000.0

func turn(view: OfferView; change: StepperChange): float =
  ## The money after a click.
  let chosen = case change
    of less: stepFrom(view.cash, -cashStep)
    of more: stepFrom(view.cash, cashStep)
    of startAgain: view.worth - view.bid.exchangeWorth
  max(min(chosen, roundDown(mostCash)), 0)

template bidAt(trade: Trade; place: BidPlace): untyped =
  trade.deals[place.deal].bids[place.bid]

proc removeExchange*(trade: Trade; place: BidPlace; number: int) =
  ## Take a player out of a bid.
  trade.bidAt(place).exchanges.delete(number)

proc changeCash(display: Display; trade: Trade; view: var OfferView; change: StepperChange) =
  let cash = view.turn(change)
  if cash == view.cash: return
  view.cash = cash
  display.change(newCashPart(display.lettering, trade.game, view))

proc askOnPage(display: Display; trade: Trade; view: var OfferView): int =
  ## Show the page, and let the person change the money there. Returns the number of the target
  ## that leads on.
  display.show(offerPage(display.lettering, trade.game, view))
  while true:
    result = display.ask
    let change = cashStepper.findChange(result)
    if change.isSome: display.changeCash(trade, view, change.get)
    elif result == removeTarget:
      view.isRemoving = not view.isRemoving
      display.change(newRemovePart(display.lettering, view.isRemoving))
      display.letPlayersOpen(not view.isRemoving)
    else: return

proc begin(trade: Trade; place: BidPlace; worth: float; isAdjusting: bool): float =
  ## The first value of the bid: what his club wants or what was offered before, but not less than
  ## somebody else offers. Returns the money in it.
  template bid: untyped = trade.bidAt(place)
  if not isAdjusting: bid.value = worth
  bid.value = max(bid.value, trade.deals[place.deal].highestBid)
  bid.cash

proc showOffer(display: Display; trade: Trade; place: BidPlace; view: OfferView): int =
  ## Let the person change the bid until they make it or leave.
  var view = view
  while true:
    template game: untyped = trade.game
    trade.look
    view.bid = trade.bidAt(place)
    view.funds = trade.countFunds(view.bid.club)
    view.isRemoving = false
    result = display.askOnPage(trade, view)
    let exchange = result - firstExchangeTarget
    if result in [makeOfferTarget, doneTarget]:
      trade.bidAt(place).value = view.cash + view.bid.exchangeWorth
      return
    elif result == exchangeTarget:
      let isSellerHuman = game.isLedByHuman(game.players[view.player].club.get)
      display.chooseExchange(trade, place, if isSellerHuman: playersAgree else: sellerWants)
    elif view.isRemoving and exchange in 0 ..< view.bid.exchanges.len:
      trade.removeExchange(place, exchange)

proc makeOffer*(display: Display; trade: Trade; place: BidPlace; isAdjusting: bool): bool =
  ## Returns whether the bid is made. There is nothing to choose for a loan or without a fee.
  let old = trade.deals[place.deal]
  if old.bids[place.bid].kind in {onLoan, withoutFee}: return true
  let worth = trade.askPrice(old.player, old.bids[place.bid].club)
  let cash = trade.begin(place, worth, isAdjusting)
  let view = OfferView(player: old.player, worth: worth, cash: cash)
  result = display.showOffer(trade, place, view) == makeOfferTarget
  if not result and keptCancelledOffers notin trade.kept: trade.storeDeal(place.deal, old)

# --- Bid decision ---
# Let a person decide about a bid for one of their players.

type Approach = object
  ## The bid, and all around it as it was before the last click.
  display: Display
  trade: Trade
  place: BidPlace
  moment: BidMoment
  team: ClubId ## of the player when all began
  deal: Deal

template bid(approach: Approach): untyped = approach.deal.bids[approach.place.bid]

template game(approach: Approach): untyped = approach.trade.game

template player(approach: Approach): untyped = approach.game.players[approach.deal.player]

proc refresh(approach: var Approach) =
  approach.trade.look
  approach.deal = approach.trade.deals[approach.place.deal]

proc isFreeToJoin(approach: Approach): bool =
  approach.trade.isFreeToJoin(approach.deal.player, approach.bid.club)

proc confirmRefusal(approach: Approach): bool =
  ## Ask again if the player can go all the same.
  if approach.bid.kind == onLoan: return true
  let name = approach.player.fullName
  proc confirm(title, reason: string): bool =
    let consequence = tr"If he decides to leave, the tribunal will set the fee."
    approach.display.confirm(Message(team: approach.team, title: title,
      text: reason & " " & consequence & " >" & tr"Refuse the offer ?"))
  if approach.player.isContractOver:
    confirm(tr"Out Of Contract",
            tr("{player} is out of contract, so you cannot prevent him leaving.", player = name))
  elif approach.isFreeToJoin:
    confirm(tr"Contract Clause",
            tr("{player} has a clause in his contract which allows him to join a bigger club.",
               player = name))
  else: true

proc askOnPage(approach: Approach; view: ApproachView): tuple[number: int; isRemoving: bool] =
  ## Show the page. Returns the number of the target that leads on.
  let display = approach.display
  display.show(approachPage(display.lettering, approach.game, view))
  while true:
    result.number = display.ask
    if result.number != removeTarget: return
    result.isRemoving = not result.isRemoving
    display.change(newApproachRemovePart(display.lettering, result.isRemoving))
    display.letPlayersOpen(not result.isRemoving)

proc askAnswer(approach: var Approach): Option[BidAnswer] =
  ## Let the person change who is exchanged, and decide. None if there is nothing to decide.
  let firstCash = approach.bid.cash
  while true:
    approach.refresh
    let (number, isRemoving) = approach.askOnPage(ApproachView(
      player: approach.deal.player, team: approach.team, bid: approach.bid, moment: approach.moment,
      firstCash: firstCash, canExchange: approach.bid.kind != onLoan and
        not approach.game.isLedByHuman(approach.bid.club)))
    let exchange = number - firstExchangeTarget
    case number
    of exchangeTarget:
      approach.display.chooseExchange(approach.trade, approach.place, buyerOffers)
    of acceptTarget: return some(accepted)
    of considerTarget: return some(considered)
    of refuseTarget:
      if approach.confirmRefusal: return some(refused)
    of doneTarget: break
    elif isRemoving and exchange in 0 ..< approach.bid.exchanges.len:
      approach.trade.removeExchange(approach.place, exchange)
    else: discard
  none(BidAnswer)

proc store(approach: Approach) = approach.trade.storeDeal(approach.place.deal, approach.deal)

proc announce(approach: Approach; answer: BidAnswer) =
  ## Say what becomes of the bid.
  let club = approach.game.clubs[approach.bid.club].englishLongName
  let offer = approach.game.describeBid(approach.deal.player, approach.bid)
  let news = case answer
    of accepted: tr("{club}'s {offer} has been accepted.", club = club, offer = offer)
    of considered:
      tr("{club}'s {offer} is under consideration. They will contact you soon for your decision.",
         club = club, offer = offer)
    of refused: tr("{club}'s {offer} has been refused.", club = club, offer = offer)
  approach.display.tell(Message(text: news, team: approach.team,
    title: tr("Approach For {player}", player = approach.player.secondName)))

proc force(approach: var Approach) =
  ## Let the bid go on although it was refused, if nothing can stop the player.
  if approach.bid.kind == onLoan: return
  if approach.player.isContractOver or approach.isFreeToJoin:
    approach.bid.isForced = true
    approach.bid.answer = some(accepted)
    approach.store

proc rememberRefusal(approach: Approach) =
  ## The next bid has to be higher.
  if approach.bid.value > approach.player.refusedOffer:
    approach.player.refusedOffer = approach.bid.value

proc decideAboutBid*(display: Display; trade: Trade; place: BidPlace; moment: BidMoment) =
  ## Ask the person until they have accepted, refused or put off the bid.
  var approach = Approach(display: display, trade: trade, place: place, moment: moment)
  approach.refresh
  approach.team = approach.player.club.get
  let answer = approach.askAnswer
  approach.bid.answer = some(answer.get(accepted))
  approach.bid.isForced = false
  approach.store
  if answer.isNone:
    trade.stopGoingOn
    return
  if answer == some(considered): trade.stopGoingOn
  approach.announce(answer.get)
  if answer == some(refused): approach.force
  if approach.bid.answer == some(refused): approach.rememberRefusal
  elif approach.game.isWantedByHuman(approach.deal, approach.display.countriesHear):
    trade.stopGoingOn

# --- Bid answers ---
# Let a club that the computer leads answer a bid, and tell the people whom it concerns.

func describeFreedom(day: DealDay; bid: Bid): string =
  ## Why a refusal does not mean much, if so. This follows on what is said of it.
  let name = day.player.secondName
  if not bid.isForced: ""
  elif day.player.isContractOver:
    " " & tr("However if {player} decides to leave, the tribunal will set the fee.", player = name)
  else:
    " " & tr("However {player} has a clause in his contract which allows him to join a bigger " &
             "club.", player = name) & " " &
      tr"If he decides to leave, the tribunal will set the fee."

func describeOwn(day: DealDay; bid: Bid): string =
  ## What becomes of a bid, for the person who has made it.
  let offer = day.game.describeBid(day.deal.player, bid)
  if bid.kind == withoutFee: return tr("Your {offer} has been received.", offer = offer)
  let answer = if bid.isForced: refused else: bid.answer.get
  case answer
  of considered: tr("Your {offer} is being considered.", offer = offer)
  of accepted: tr("Your {offer} has been accepted.", offer = offer)
  of refused: tr("Your {offer} has been refused.", offer = offer) & day.describeFreedom(bid)

func describeWaiting(club, offer: string; kind: TransferKind; moment: BidMoment): string =
  ## A bid that is not decided about yet.
  if moment != newBid: tr("{club} have made a new {offer}.", club = club, offer = offer)
  elif kind == onLoan: tr("{club} have made an {offer}.", club = club, offer = offer)
  else: tr("{club} have made a {offer}.", club = club, offer = offer)

func describeAccepted(club, offer: string; kind: TransferKind; moment: BidMoment): string =
  case moment
  of newBid:
    if kind == onLoan: tr("{club} have had an {offer} accepted.", club = club, offer = offer)
    else: tr("{club} have had a {offer} accepted.", club = club, offer = offer)
  of changedBid: tr("{club} have had a new {offer} accepted.", club = club, offer = offer)
  of lastChance: tr("{club}'s {offer} has been accepted.", club = club, offer = offer)

func describeRefused(club, offer: string; kind: TransferKind; moment: BidMoment): string =
  case moment
  of newBid:
    if kind == onLoan: tr("{club} have had an {offer} refused.", club = club, offer = offer)
    else: tr("{club} have had a {offer} refused.", club = club, offer = offer)
  of changedBid: tr("{club} have had a new {offer} refused.", club = club, offer = offer)
  of lastChance: tr("{club}'s {offer} has been refused.", club = club, offer = offer)

func describeOther(day: DealDay; bid: Bid; moment: BidMoment): string =
  ## The same for a person who only hears of it.
  let (club, offer) = (day.clubName(bid.club), day.game.describeBid(day.deal.player, bid))
  if bid.kind == withoutFee: return tr("{club} have made an {offer}.", club = club, offer = offer)
  if bid.answer == some(considered): return describeWaiting(club, offer, bid.kind, moment)
  let isRefused = bid.isForced or bid.answer == some(refused)
  let news = if isRefused: describeRefused(club, offer, bid.kind, moment)
             else: describeAccepted(club, offer, bid.kind, moment)
  news & day.describeFreedom(bid)

proc tellOthers(day: var DealDay; title, text: string) =
  ## Tell the person who is interested in the player. On the player's own page they can lose their
  ## interest and find it again; what they had begun to read they still see to its end.
  var message = Message(title: title, text: text)
  const factfileTarget = 0
  var buttons = newPage(day.display.lettering)
  buttons.addFactfile(factfileTarget, day.deal.player)
  var isRead = false
  while not isRead:
    let listener = day.listener
    message.heading = if listener.isSome: "" else: gameName
    if listener.isSome: message.team = listener.get
    isRead = day.display.askAbout(message, buttons) != factfileTarget
    day.readAll

proc tellAnswer(day: var DealDay; bid: Bid; moment: BidMoment) =
  let title = tr("Approach For {player}", player = day.player.secondName)
  if day.isHuman(bid.club): day.tell(bid.club, title, day.describeOwn(bid))
  elif day.listener.isSome: day.tellOthers(title, day.describeOther(bid, moment))

proc letClubAnswer*(display: Display; trade: Trade; place: BidPlace; moment: BidMoment) =
  ## The days do not go by on their own any longer if somebody has to act now.
  trade.answerBid(place, moment)
  var day = DealDay(display: display, trade: trade, number: place.deal,
                    deal: trade.deals[place.deal])
  let bid = day.deal.bids[place.bid]
  day.tellAnswer(bid, moment)
  if bid.answer != some(refused) and
      day.game.isWantedByHuman(day.deal, display.countriesHear):
    trade.stopGoingOn

proc letSellerDecide*(display: Display; trade: Trade; place: BidPlace;
                      moment: BidMoment): bool {.discardable.} =
  ## Let whoever leads the club of the player decide about a bid. True if that was a person, who may
  ## have looked around meanwhile and changed other things.
  result = trade.game.isForPerson(trade.deals[place.deal])
  if result: display.decideAboutBid(trade, place, moment)
  else: display.letClubAnswer(trade, place, moment)
