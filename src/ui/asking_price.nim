## The page for choosing what a club wants for one of its players.

import std/options
import ../sim/games
import bars, money, names, page, paragraphs, stepper

type AskingPriceView* = object
  player*: PlayerId
  estimate*: float ## what he is worth
  limit*: float ## the board allows no higher price
  price*: float ## as chosen so far

const
  priceStepper* = Stepper(label: "Asking Price", first: 1, room: 4)
  setPriceTarget* = 4
  automaticTarget* = 5
  dialogArea = area(20, 120, 601, 301)
  rowCount = 12
  wordsArea = area(30, 130, 580, 23) ## of the first row
  labelWeights = [3, 2, 2, 2]
  buttonWeights = [1, 3, 1]

func addWords(page: var Page; game: Game; view: AskingPriceView): Area =
  ## What to know about the price, and where the row for choosing it is: right below.
  let rows = page.addParagraphs(wordsArea,
    game.players[view.player].fullName & "'s estimated value is " & describeAmount(view.estimate) &
    ". The board will limit his value at " & describeAmount(view.limit) &
    " to avoid pricing him out of the market.", style(large, silver))
  dialogArea.inside(2).rows(rowCount)[rows]

func askingPricePage*(lettering: Lettering; game: Game; view: AskingPriceView): Page =
  template player: untyped = game.players[view.player]
  template club: untyped = game.clubs[player.club.get]
  result = newPage(lettering)
  result.addTitle(club.englishLongName, club.homeColors)
  result.addSubtitle(player.secondName & " Asking Price")
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  result.addShade(dialogArea)
  let row = result.addWords(game, view)
  result.addStepper(row, row.columns(labelWeights)[0], priceStepper, describePrice(view.price))
  result.addBar(bottomBar, [
    barButton(some(setPriceTarget), @["Set Asking", "Price"], tiny),
    barButton(some(doneTarget), @["Cancel"], large),
    barButton(some(automaticTarget), @["Automatic", "Ask Price"], tiny)], buttonWeights)

func newPricePart*(lettering: Lettering; game: Game; view: AskingPriceView): Page =
  ## The price alone, for the page that is there.
  var measured = newPage(lettering)
  let row = measured.addWords(game, view)
  result = newPage(lettering)
  result.showAmount(row, priceStepper, describePrice(view.price))
