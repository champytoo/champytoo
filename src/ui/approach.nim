## The page on which a person decides about a bid for one of their players.

import std/options
import ../sim/games
import ../sim/transfers/deals
import bars, dialog, languages, money, names, offer, page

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

  switchesArea = area(0, 57, 211, 21)
  waitingWeights = [1, 3, 1]
  textStyle = style(large, silver)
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
    let areas = switchesArea.columns(3)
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
  result.addSwitch(switchesArea.columns(3)[1], tr"Remove", removeTarget, isRemoving)
