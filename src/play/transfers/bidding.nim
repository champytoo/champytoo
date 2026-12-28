## Let a person choose what their club offers for a player.

import std/options
import ../../sim/amounts
import ../../ui/[bars, display, exchange, offer, stepper]
import part_exchange, trade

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

proc changeCash(display: Display; trade: Trade; view: var OfferView;
                change: StepperChange) =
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

proc makeOffer*(display: Display; trade: Trade; place: BidPlace;
                isAdjusting: bool): bool =
  ## Returns whether the bid is made. There is nothing to choose for a loan or without a fee.
  let old = trade.deals[place.deal]
  if old.bids[place.bid].kind in {onLoan, withoutFee}: return true
  let worth = trade.askPrice(old.player, old.bids[place.bid].club)
  let cash = trade.begin(place, worth, isAdjusting)
  let view = OfferView(player: old.player, worth: worth, cash: cash)
  result = display.showOffer(trade, place, view) == makeOfferTarget
  if not result and keptCancelledOffers notin trade.kept: trade.storeDeal(place.deal, old)
