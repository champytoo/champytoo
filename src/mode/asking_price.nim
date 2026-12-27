## Let a manager choose the price of one of their players.

import std/options
import ../sim/[amounts, contracts, games]
import ../ui/[asking_price, bars, display, stepper]
import transfer_office

const priceStep = 1000.0 ## before prices went up; also the lowest price

func turn(view: AskingPriceView; change: StepperChange; worth, step: float): float =
  ## The price after a click.
  let chosen = case change
    of less: stepFrom(view.price, -step)
    of more: stepFrom(view.price, step)
    of startAgain: worth
  max(min(chosen, view.limit), step)

proc choosePrice*(display: Display; office: TransferOffice; id: PlayerId): Option[float] =
  ## The new price, which is 0 if it is to follow what the player is worth, or none.
  let game = office.readGame
  let worth = office.estimateWorth(id)
  let step = priceStep * office.readPriceLevel
  var view = AskingPriceView(player: id, estimate: roundDown(worth), price: roundDown(worth),
                             limit: game.players[id].limitPrice(worth))
  display.show(askingPricePage(display.lettering, game, view))
  while true:
    let number = display.ask
    let change = priceStepper.findChange(number)
    if change.isSome:
      let price = view.turn(change.get, worth, step)
      if price != view.price:
        view.price = price
        display.change(newPricePart(display.lettering, game, view))
    elif number == setPriceTarget: return some(view.price)
    elif number == automaticTarget: return some(0.0)
    elif number == doneTarget: return none(float)
