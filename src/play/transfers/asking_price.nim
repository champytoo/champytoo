## Let a manager choose the price of one of their players.

import std/options
import ../../sim/[amounts, games]
import ../../sim/transfers/contracts
import ../../ui/[asking_price, bars, display, stepper]
import trade

const priceStep = 1000.0 ## also the lowest price

func turn(view: AskingPriceView; change: StepperChange; worth: float): float =
  ## The price after a click.
  let chosen = case change
    of less: stepFrom(view.price, -priceStep)
    of more: stepFrom(view.price, priceStep)
    of startAgain: worth
  max(min(chosen, view.limit), priceStep)

proc choosePrice*(display: Display; trade: Trade; id: PlayerId): Option[float] =
  ## The new price, which is 0 if it is to follow what the player is worth, or none.
  template game: untyped = trade.game
  trade.look
  let worth = trade.estimateWorth(id)
  var view = AskingPriceView(player: id, estimate: roundDown(worth), price: roundDown(worth),
                             limit: game.players[id].limitPrice(worth))
  display.show(askingPricePage(display.lettering, game, view))
  while true:
    let number = display.ask
    let change = priceStepper.findChange(number)
    if change.isSome:
      let price = view.turn(change.get, worth)
      if price != view.price:
        view.price = price
        display.change(newPricePart(display.lettering, game, view))
    elif number == setPriceTarget: return some(view.price)
    elif number == automaticTarget: return some(0.0)
    elif number == doneTarget: break
  none(float)
