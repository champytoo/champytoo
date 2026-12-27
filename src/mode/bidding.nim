## Let a person choose what their club offers for a player.

import std/options
import ../sim/amounts
import ../ui/[bars, display, exchange, offer, stepper]
import part_exchange, transfer_office

const
  cashStep = 1000.0 ## before prices went up, like the next one
  mostCash = 50_000_000.0

func turn(view: OfferView; change: StepperChange; priceLevel: float): float =
  ## The money after a click.
  let step = cashStep * priceLevel
  let chosen = case change
    of less: stepFrom(view.cash, -step)
    of more: stepFrom(view.cash, step)
    of startAgain: view.worth - view.bid.exchangeWorth
  max(min(chosen, roundDown(mostCash * priceLevel)), 0)

proc read(office: TransferOffice; place: BidPlace): Deal = office.readDeals[place.deal]

proc removeExchange*(office: TransferOffice; place: BidPlace; number: int) =
  ## Take a player out of a bid.
  var deal = office.read(place)
  deal.bids[place.bid].exchanges.delete(number)
  office.storeDeal(place.deal, deal)

proc changeCash(display: Display; office: TransferOffice; game: Game; view: var OfferView;
                change: StepperChange) =
  let cash = view.turn(change, office.readPriceLevel)
  if cash == view.cash: return
  view.cash = cash
  display.change(newCashPart(display.lettering, game, view))

proc askOnPage(display: Display; office: TransferOffice; game: Game; view: var OfferView): int =
  ## Show the page, and let the person change the money there. Returns the number of the target
  ## that leads on.
  display.show(offerPage(display.lettering, game, view))
  while true:
    result = display.ask
    let change = cashStepper.findChange(result)
    if change.isSome: display.changeCash(office, game, view, change.get)
    elif result == removeTarget:
      view.isRemoving = not view.isRemoving
      display.change(newRemovePart(display.lettering, view.isRemoving))
      display.letPlayersOpen(not view.isRemoving)
    else: return

proc storeValue(office: TransferOffice; place: BidPlace; value: float) =
  var deal = office.read(place)
  deal.bids[place.bid].value = value
  office.storeDeal(place.deal, deal)

proc begin(office: TransferOffice; place: BidPlace; worth: float; isAdjusting: bool): float =
  ## The first value of the bid: what his club wants or what was offered before, but not less than
  ## somebody else offers. Returns the money in it.
  var deal = office.read(place)
  let old = if isAdjusting: deal.bids[place.bid].value else: worth
  deal.bids[place.bid].value = old
  deal.bids[place.bid].value = max(old, deal.highestBid)
  office.storeDeal(place.deal, deal)
  deal.bids[place.bid].cash

proc showOffer(display: Display; office: TransferOffice; place: BidPlace; view: OfferView): int =
  ## Let the person change the bid until they make it or leave.
  var view = view
  while true:
    let game = office.readGame
    view.bid = office.read(place).bids[place.bid]
    view.funds = office.countFunds(view.bid.club)
    view.isRemoving = false
    result = display.askOnPage(office, game, view)
    let exchange = result - firstExchangeTarget
    if result in [makeOfferTarget, doneTarget]:
      office.storeValue(place, view.cash + view.bid.exchangeWorth)
      return
    elif result == exchangeTarget:
      let isSellerHuman = game.isLedByHuman(game.players[view.player].club.get)
      display.chooseExchange(office, place, if isSellerHuman: playersAgree else: sellerWants)
    elif view.isRemoving and exchange in 0 ..< view.bid.exchanges.len:
      office.removeExchange(place, exchange)

proc makeOffer*(display: Display; office: TransferOffice; place: BidPlace;
                isAdjusting: bool): bool =
  ## Returns whether the bid is made. There is nothing to choose for a loan or without a fee.
  let old = office.read(place)
  if old.bids[place.bid].kind in {onLoan, withoutFee}: return true
  let worth = office.askPrice(old.player, old.bids[place.bid].club)
  let cash = office.begin(place, worth, isAdjusting)
  let view = OfferView(player: old.player, worth: worth, cash: cash)
  result = display.showOffer(office, place, view) == makeOfferTarget
  if not result and not office.keepsCancelledOffers: office.storeDeal(place.deal, old)
