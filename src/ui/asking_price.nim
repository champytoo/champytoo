## The page for choosing what a club wants for one of its players.

import std/options
import ../sim/games
import bars, dialog, languages, money, names, page, stepper

type AskingPriceView* = object
  player*: PlayerId
  estimate*: float ## what he is worth
  limit*: float ## the board allows no higher price
  price*: float ## as chosen so far

const
  priceStepper* = Stepper(label: english"Asking Price", first: 1, room: 4)
  setPriceTarget* = 4
  automaticTarget* = 5
  priceDialog = Dialog(area: area(20, 120, 601, 301), rowCount: 12)
  labelWeights = [3, 2, 2, 2]
  buttonWeights = [1, 3, 1]

func addWords(page: var Page; game: Game; view: AskingPriceView): Area =
  ## What to know about the price, in a dim area. Returns the row for choosing it, right below.
  let rows = page.addDialog(priceDialog,
    tr("{name}'s estimated value is {value}. The board will limit his value at {limit} to avoid " &
       "pricing him out of the market.", name = game.players[view.player].fullName,
       value = describeAmount(view.estimate), limit = describeAmount(view.limit)))
  priceDialog.row(rows)

func askingPricePage*(lettering: Lettering; game: Game; view: AskingPriceView): Page =
  template player: untyped = game.players[view.player]
  template club: untyped = game.clubs[player.club.get]
  result = newPage(lettering)
  result.addTitle(club.englishLongName, club.homeColors)
  result.addSubtitle(tr("{name} Asking Price", name = player.secondName))
  result.opening.start = some(priceStepper.first)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  let row = result.addWords(game, view)
  result.addStepper(row, row.columns(labelWeights)[0], priceStepper, describePrice(view.price))
  result.addBar(bottomBar, [
    barButton(some(setPriceTarget), tr"Set Asking Price".inRows, tiny),
    cancelButton,
    barButton(some(automaticTarget), tr"Automatic Ask Price".inRows, tiny)], buttonWeights)
  result.back = some(doneTarget)

func newPricePart*(lettering: Lettering; game: Game; view: AskingPriceView): Page =
  ## The price alone, for the page that is there.
  var measured = newPage(lettering)
  let row = measured.addWords(game, view)
  result = newPage(lettering)
  result.showAmount(row, priceStepper, describePrice(view.price))
