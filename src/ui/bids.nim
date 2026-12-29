## The pages about bids for players: what a club asks and offers, and what a person decides.

import std/options
import ../sim/games
import ../sim/clubs/finances
import ../sim/transfers/deals
import languages, names, page, page_parts, wording

# --- Bids ---
# Bids in words.

func describeBid*(game: Game; player: PlayerId; bid: Bid): string =
  ## Such as `£1.5M part exchange offer for John Smith of Arsenal`.
  let name = game.players[player].fullName
  let seller = game.players[player].club.get
  case bid.kind
  of onLoan:
    tr("approach to sign {name} on loan", name = name, context = "Your ... has been accepted.")
  of withoutFee:
    tr("approach to sign {name} on a free transfer", name = name,
       context = "Your ... has been accepted.")
  of unlisted, listed, onRequest, contractEnding, asPlayerManager:
    let (amount, club) = (describeAmount(bid.value), game.clubs[seller].englishLongName)
    if seller in game.unattached:
      if bid.exchanges.len == 0:
        tr("{amount} offer for {name}", amount = amount, name = name,
           context = "Your ... has been accepted.")
      else:
        tr("{amount} part exchange offer for {name}", amount = amount, name = name,
           context = "Your ... has been accepted.")
    elif bid.exchanges.len == 0:
      tr("{amount} offer for {name} of {club}", amount = amount, name = name, club = club,
         context = "Your ... has been accepted.")
    else:
      tr("{amount} part exchange offer for {name} of {club}", amount = amount, name = name,
         club = club, context = "Your ... has been accepted.")

# --- Asking price ---
# The page for choosing what a club wants for one of its players.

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

# --- Offer ---
# The page for offering a club money and players for one of its own.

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
  cashStepper* = Stepper(label: english"Cash Offering", first: 3, room: 10)
  makeOfferTarget* = 6
  firstExchangeTarget* = 10 ## the others follow
  offerDialog = Dialog(area: area(20, 120, 601, 301), rowCount: 12)
  offerColumns = [3, 2, 2, 2]

  textStyle = style(large, silver)
  totalStyle = style(large, lightCyan)
  totalPart = 1 ## the number under which its background is remembered
  switchesArea = area(0, 57, 141, 21)
  bottomWeights = [1, 4]

func addSwitch(page: var Page; area: Area; text: string; number: int; isOn = false) =
  ## A small button that is white while it is on.
  page.addButton(area, [text], none(int), style(tiny, if isOn: black else: white),
                 box(if isOn: white else: gray))
  page.targets.add Target(number: number, area: area, box: some(box(gray)))

func addExchanges(page: var Page; game: Game; bid: Bid; firstRow: int) =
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
  page.writeLeft(columns[0], " " & tr"Total Value", textStyle)
  page.writeLeft(columns[1], describePrice(total), totalStyle)

func explain(game: Game; view: OfferView): string =
  ## What to know about the price. A player without a club still has one in the records.
  let name = game.players[view.player].fullName
  let seller = game.players[view.player].club.get
  let club = game.clubs[seller].englishLongName
  let hasNoClub = seller in game.unattached
  if view.worth == 0:
    tr("{name} is currently available on a free transfer.", name = name) & " >" &
      (if hasNoClub: tr"His club cannot demand any fee for him."
       else: tr("{club} cannot demand any fee for him.", club = club))
  else:
    let price = describeAmount(view.worth)
    (if hasNoClub: tr("{name} is valued by his club at {price}.", name = name, price = price)
     else: tr("{name} is valued by {club} at {price}.", name = name, club = club,
              price = price)) & " >" &
      (if view.funds > 0: tr("There is {money} available to spend.",
                             money = describePrice(roundDown(view.funds)))
       else: tr"There is no money available to spend.")

func total(view: OfferView): float = view.cash + view.bid.exchangeWorth

func offerPage*(lettering: Lettering; game: Game; view: OfferView): Page =
  template club: untyped = game.clubs[view.bid.club]
  result = newPage(lettering)
  result.addTitle(club.englishLongName, club.homeColors)
  result.addSubtitle(tr("Offer For {name}", name = game.players[view.player].secondName))
  result.opening.start = some(cashStepper.first)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  let switches = switchesArea.columns(2)
  result.addSwitch(switches[0], tr"Exchange", exchangeTarget)
  result.addSwitch(switches[1], tr"Remove", removeTarget)
  let first = result.addDialog(offerDialog, game.explain(view))
  let row = offerDialog.row(first)
  result.addStepper(row, row.columns(offerColumns)[0], cashStepper, describePrice(view.cash))
  result.addExchanges(game, view.bid, first + 1)
  if view.bid.exchanges.len > 0:
    let totalRow = offerDialog.row(first + 1 + view.bid.exchanges.len)
    result.keep(totalRow.columns(offerColumns)[1], totalPart)
    result.addTotal(totalRow, view.total)
  result.addBar(bottomBar, [barButton(some(makeOfferTarget), tr"Make Offer".inRows, tiny),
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
  result.addSwitch(switchesArea.columns(2)[1], tr"Remove", removeTarget, isRemoving)

# --- Approach ---
# The page on which a person decides about a bid for one of their players.

type ApproachView* = object
  player*: PlayerId
  team*: ClubId ## that he belongs to
  bid*: Bid
  moment*: BidMoment
  firstCash*: float ## the money before the exchange players were changed
  canExchange*: bool ## the other club lets the person choose among its players

const
  factfileTarget* = 2
  acceptTarget* = 3
  considerTarget* = 4
  refuseTarget* = 5

  wideSwitchesArea = area(0, 57, 211, 21)
  waitingWeights = [1, 3, 1]
  oldPriceStyle = style(large, paleGray)

func explain(game: Game; view: ApproachView): string =
  let club = game.clubs[view.bid.club].englishLongName
  let name = game.players[view.player].fullName
  result = if view.bid.kind == onLoan:
             tr("{club} have made an approach to sign {name} on loan.", club = club, name = name)
           else:
             case view.moment
             of newBid: tr("{club} have made an offer for {name}.", club = club, name = name)
             of changedBid:
               tr("{club} have made a new offer for {name}.", club = club, name = name)
             of lastChance: tr("{club} made an offer for {name}.", club = club, name = name)
  if view.moment == lastChance: result.add " >" & tr"Please accept or refuse the offer."

func addPrice(page: var Page; game: Game; view: ApproachView; first: int) =
  ## What the club offers, from this row on.
  let columns = offerDialog.row(first).columns(offerColumns)
  page.writeLeft(columns[0], " " & tr"Cash Offering", textStyle)
  page.writeLeft(columns[1], describePrice(view.bid.cash), textStyle)
  if view.bid.cash != view.firstCash:
    page.writeLeft(columns[2], " " & tr("(was {price})", price = describePrice(view.firstCash)),
                   oldPriceStyle)
  page.addExchanges(game, view.bid, first + 1)
  if view.bid.exchanges.len > 0:
    page.addTotal(offerDialog.row(first + 1 + view.bid.exchanges.len), view.bid.value)

func addAnswers(page: var Page; view: ApproachView; isContractOver: bool) =
  ## The buttons at the bottom. Without a contract there is nothing to decide.
  let accept = barButton(some(acceptTarget), tr"Accept Offer".inRows, tiny)
  let consider = barButton(some(considerTarget), @[tr"Consider"], large)
  let refuse = barButton(some(refuseTarget), tr"Refuse Offer".inRows, tiny)
  if isContractOver: page.addDone
  elif view.moment == lastChance: page.addBar(bottomBar, [accept, refuse])
  else: page.addBar(bottomBar, [accept, consider, refuse], waitingWeights)
  # A player should not be sold by a press too many.
  if not isContractOver:
    page.opening.start = some(if view.moment == lastChance: refuseTarget else: considerTarget)

func approachPage*(lettering: Lettering; game: Game; view: ApproachView): Page =
  template player: untyped = game.players[view.player]
  template club: untyped = game.clubs[view.team]
  result = newPage(lettering)
  result.addTitle(club.englishLongName, club.homeColors)
  result.addSubtitle(tr("Approach For {name}", name = player.secondName))
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if view.canExchange:
    let areas = wideSwitchesArea.columns(3)
    result.addSwitch(areas[0], tr"Exchange", exchangeTarget)
    result.addSwitch(areas[1], tr"Remove", removeTarget)
    result.addFactfile(factfileTarget, view.player, areas[2])
  else: result.addFactfile(factfileTarget, view.player)
  let first = result.addDialog(offerDialog, game.explain(view))
  if view.bid.kind != onLoan and view.bid.value != 0: result.addPrice(game, view, first)
  result.addAnswers(view, player.isContractOver)

func newApproachRemovePart*(lettering: Lettering; isRemoving: bool): Page =
  ## The button to take players out alone.
  result = newPage(lettering)
  result.addSwitch(wideSwitchesArea.columns(3)[1], tr"Remove", removeTarget, isRemoving)

# --- Exchange ---
# The page with the players who can be a part of the price for another one.

type
  ExchangeSide* = enum
    ## Whose word the list is.
    sellerWants ## from the shortlist of the club that sells
    buyerOffers ## the club that buys would let them go
    playersAgree ## both clubs are led by people, so it depends on the players
  ExchangeCandidate* = object
    id*: PlayerId
    worth*: float
  ExchangeView* = object
    side*: ExchangeSide
    buyer*, seller*: ClubId
    candidates*: seq[ExchangeCandidate]
    namesWrongClub*: bool ## the bug of the original that the list says it is the seller's

const
  switchArea = area(0, 57, 101, 21)
  listDialog = Dialog(area: area(20, 120, 601, 301), rowCount: 15)
  halfWeights = [5, 2, 2, 5, 2, 2]
  halfColumns = halfWeights.len div 2
  nameStyle = style(large, silver)
  positionStyle = style(small, lightCyan)
  worthStyle = style(medium, orange)

func explain(game: Game; view: ExchangeView): string =
  case view.side
  of sellerWants: tr("{club} are interested in the following :-",
                     club = game.clubs[view.seller].englishLongName)
  of buyerOffers:
    let club = if view.namesWrongClub: view.seller else: view.buyer
    tr("{club} will exchange any of the following :-", club = game.clubs[club].englishLongName)
  of playersAgree: tr"The following players are interested :-"

func describeNobody*(game: Game; view: ExchangeView): string =
  ## What to tell if there is nobody to choose.
  case view.side
  of sellerWants: tr("{club} are not interested in anyone.",
                     club = game.clubs[view.seller].englishLongName)
  of buyerOffers: tr("{club} will not exchange anyone.",
                     club = game.clubs[view.buyer].englishLongName)
  of playersAgree: tr"No players are interested."

func leader*(view: ExchangeView): ClubId =
  ## The club whose name is above the page.
  case view.side
  of sellerWants, playersAgree: view.buyer
  of buyerOffers: view.seller

func candidateRow(place, count: int): seq[Area] =
  ## The columns for a candidate. They are in two halves, half a row below the others.
  let isRight = count > 1 and place >= count div 2
  let row = place - (if isRight: count div 2 else: 0) + 1
  var area = listDialog.row(row)
  area.y += listDialog.row(0).height div 2
  let columns = area.columns(halfWeights)
  if isRight: columns[halfColumns .. ^1] else: columns[0 ..< halfColumns]

func addCandidate(page: var Page; game: Game; view: ExchangeView; place: int) =
  template player: untyped = game.players[view.candidates[place].id]
  let columns = candidateRow(place, view.candidates.len)
  page.writeLeft(columns[0], " " & player.shortName, nameStyle)
  page.addTarget(firstExchangeTarget + place, columns[0], player = some(view.candidates[place].id))
  page.writeLeft(columns[1], " " & player.describePositions, positionStyle)
  page.writeLeft(columns[2], " " & describePrice(view.candidates[place].worth), worthStyle)

func exchangePage*(lettering: Lettering; game: Game; view: ExchangeView): Page =
  template club: untyped = game.clubs[view.leader]
  result = newPage(lettering)
  result.addTitle(club.englishLongName, club.homeColors)
  result.addSubtitle(tr"Part Exchange")
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  result.addSwitch(switchArea, tr"Exchange", exchangeTarget)
  discard result.addDialog(listDialog, game.explain(view), mostRows = 1)
  for place in 0 ..< view.candidates.len: result.addCandidate(game, view, place)
  result.addBar(bottomBar, [cancelButton])
  result.back = some(doneTarget)

func newChoosingPart*(lettering: Lettering; isChoosing: bool): Page =
  ## The button that lets clicks choose alone.
  result = newPage(lettering)
  result.addSwitch(switchArea, tr"Exchange", exchangeTarget, isChoosing)
