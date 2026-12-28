## The page for offering a club money and players for one of its own.

import std/options
import ../sim/[amounts, games]
import ../sim/transfers/deals
import bars, dialog, money, names, page, stepper

type OfferView* = object
  player*: PlayerId
  bid*: Bid
  cash*: float ## as chosen so far
  worth*: float ## what his club wants for him
  funds*: float ## that the other club has
  isRemoving*: bool ## a click on an exchange player takes him out

const
  exchangeTarget* = 0
  removeTarget* = 1
  cashStepper* = Stepper(label: "Cash Offering", first: 3, room: 10)
  makeOfferTarget* = 6
  firstExchangeTarget* = 10 ## the others follow
  offerDialog* = Dialog(area: area(20, 120, 601, 301), rowCount: 12)
  offerColumns* = [3, 2, 2, 2]

  textStyle = style(large, silver)
  totalStyle = style(large, lightCyan)
  totalPart = 1 ## the number under which its background is remembered
  switchesArea = area(0, 57, 141, 21)
  bottomWeights = [1, 4]

func addSwitch*(page: var Page; area: Area; text: string; number: int; isOn = false) =
  ## A small button that is white while it is on.
  page.addButton(area, [text], none(int), style(tiny, if isOn: black else: white),
                 box(if isOn: white else: gray))
  page.targets.add Target(number: number, area: area, box: some(box(gray)))

func addExchanges*(page: var Page; game: Game; bid: Bid; firstRow: int) =
  ## The players who are a part of the bid.
  for i, exchange in bid.exchanges:
    let row = offerDialog.row(firstRow + i)
    let columns = row.columns(offerColumns)
    page.writeLeft(columns[0], " + " & game.players[exchange.player].fullName, textStyle)
    page.addTarget(firstExchangeTarget + i, columns[0], player = some(exchange.player))
    page.writeLeft(columns[1], describePrice(exchange.worth), textStyle)

func addTotal*(page: var Page; row: Area; total: float) =
  ## What the bid is worth with all players.
  let columns = row.columns(offerColumns)
  page.writeLeft(columns[0], " Total Value", textStyle)
  page.writeLeft(columns[1], describePrice(total), totalStyle)

func nameSeller(game: Game; club: ClubId; asFirstWord: bool): string =
  ## A player without a club still has one in the records.
  if club notin game.unattached: game.clubs[club].englishLongName
  elif asFirstWord: "His club"
  else: "his club"

func explain(game: Game; view: OfferView): string =
  ## What to know about the price.
  let name = game.players[view.player].fullName
  let seller = game.players[view.player].club.get
  if view.worth == 0:
    name & " is currently available on a free transfer. >" & game.nameSeller(seller, true) &
      " cannot demand any fee for him."
  else:
    name & " is valued by " & game.nameSeller(seller, false) & " at " &
      describeAmount(view.worth) & ". >There is " &
      (if view.funds > 0: describePrice(roundDown(view.funds)) else: "no money") &
      " available to spend."

func total(view: OfferView): float = view.cash + view.bid.exchangeWorth

func offerPage*(lettering: Lettering; game: Game; view: OfferView): Page =
  template club: untyped = game.clubs[view.bid.club]
  result = newPage(lettering)
  result.addTitle(club.englishLongName, club.homeColors)
  result.addSubtitle("Offer For " & game.players[view.player].secondName)
  result.opening.start = some(cashStepper.first)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  let switches = switchesArea.columns(2)
  result.addSwitch(switches[0], "Exchange", exchangeTarget)
  result.addSwitch(switches[1], "Remove", removeTarget)
  let first = result.addDialog(offerDialog, game.explain(view))
  let row = offerDialog.row(first)
  result.addStepper(row, row.columns(offerColumns)[0], cashStepper, describePrice(view.cash))
  result.addExchanges(game, view.bid, first + 1)
  if view.bid.exchanges.len > 0:
    let totalRow = offerDialog.row(first + 1 + view.bid.exchanges.len)
    result.keep(totalRow.columns(offerColumns)[1], totalPart)
    result.addTotal(totalRow, view.total)
  result.addBar(bottomBar, [barButton(some(makeOfferTarget), @["Make", "Offer"], tiny),
                            cancelButton], bottomWeights)
  result.back = some(doneTarget)

func newCashPart*(lettering: Lettering; game: Game; view: OfferView): Page =
  ## The money and the total alone, for the page that is there.
  var measured = newPage(lettering)
  let first = measured.addDialog(offerDialog, game.explain(view))
  result = newPage(lettering)
  result.showAmount(offerDialog.row(first), cashStepper, describePrice(view.cash))
  if view.bid.exchanges.len > 0:
    let row = offerDialog.row(first + 1 + view.bid.exchanges.len)
    let area = row.columns(offerColumns)[1]
    result.putBack(area, totalPart)
    result.writeLeft(area, describePrice(view.total), totalStyle)

func newRemovePart*(lettering: Lettering; isRemoving: bool): Page =
  ## The button to take players out alone.
  result = newPage(lettering)
  result.addSwitch(switchesArea.columns(2)[1], "Remove", removeTarget, isRemoving)
