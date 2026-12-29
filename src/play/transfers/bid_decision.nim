## Let a person decide about a bid for one of their players.

import std/options
import ../../ui/[approach, bars, bids, display, exchange as exchange_page, languages,
                 names, offer]
import bidding, part_exchange, trade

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

proc decideAboutBid*(display: Display; trade: Trade; place: BidPlace;
                     moment: BidMoment) =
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
  elif approach.game.isWantedByHuman(approach.deal): trade.stopGoingOn
