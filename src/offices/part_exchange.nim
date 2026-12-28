## Let a person choose a player who becomes a part of the price for another one.

import std/options
import ../sim/swap_sorting
import ../ui/[bars, display, exchange, offer]
import transfer_office

type Swap = object
  ## The deal in question.
  display: Display
  office: TransferOffice
  place: BidPlace
  deal: Deal

template game(swap: Swap): untyped = swap.office.game

template bid(swap: Swap): untyped = swap.deal.bids[swap.place.bid]

template buyer(swap: Swap): untyped = swap.game.clubs[swap.bid.club]

func sellerId(swap: Swap): ClubId = swap.game.players[swap.deal.player].club.get

func findReplaced(swap: Swap; player: PlayerId): Option[PlayerId] =
  ## In whose place the club that sells wants a player, if it has thought of him already.
  template club: untyped = swap.game.clubs[swap.sellerId]
  let place = club.findOnShortlist(player)
  if place.isSome: club.shortlist[place.get].insteadOf else: none(PlayerId)

proc isPossible(swap: Swap; player: PlayerId; replaces = none(PlayerId)): bool =
  ## Would everybody take part?
  let (office, seller) = (swap.office, swap.sellerId)
  office.askSeller(player, seller, isLoan = false).isNone and
    office.wouldTalk(player, seller) and
    office.findHindrance(seller, player, isLoan = false, replaces) == nothingHinders

proc isWanted(swap: Swap; player: PlayerId; side: ExchangeSide): bool =
  ## Does he belong in the list?
  case side
  of sellerWants:
    swap.game.clubs[swap.sellerId].findOnShortlist(player).isSome and
      swap.isPossible(player, swap.findReplaced(player))
  of playersAgree: swap.isPossible(player)
  of buyerOffers:
    # The buyer does not want to give more than it has offered.
    swap.isPossible(player) and
      swap.office.askPrice(player, swap.bid.club) + swap.bid.exchangeWorth <= swap.bid.value

proc listCandidates(swap: Swap; side: ExchangeSide): seq[ExchangeCandidate] =
  ## The dearest first.
  for i in 0 ..< swap.buyer.squadSize:
    let player = swap.buyer.squad[i].get
    if swap.isWanted(player, side):
      result.add ExchangeCandidate(id: player, worth: swap.office.askPrice(player, swap.bid.club))
  result.sortBySwapping(proc (one, other: ExchangeCandidate): bool = one.worth > other.worth)

proc add(swap: Swap; candidate: ExchangeCandidate) =
  ## Make a player a part of the price.
  let exchange = Exchange(player: candidate.id, worth: candidate.worth,
                          replaces: swap.findReplaced(candidate.id))
  swap.office.deals[swap.place.deal].bids[swap.place.bid].exchanges.add exchange

proc choose(swap: Swap; view: ExchangeView) =
  ## Show the list until one of them is chosen, or none.
  let display = swap.display
  while true:
    display.show(exchangePage(display.lettering, swap.game, view))
    var isChoosing = false
    var number = display.ask
    while number == exchangeTarget:
      isChoosing = not isChoosing
      display.change(newChoosingPart(display.lettering, isChoosing))
      display.letPlayersOpen(not isChoosing)
      number = display.ask
    let place = number - firstExchangeTarget
    if number == doneTarget: return
    if isChoosing and place in 0 ..< view.candidates.len:
      swap.add(view.candidates[place])
      return

proc chooseExchange*(display: Display; office: TransferOffice; place: BidPlace;
                     side: ExchangeSide) =
  ## Add a player of the club that buys to its bid.
  office.look
  let swap = Swap(display: display, office: office, place: place, deal: office.deals[place.deal])
  let host = if side == buyerOffers: swap.sellerId else: swap.bid.club
  if swap.bid.exchanges.len >= mostExchanges:
    display.tell(Message(team: host, title: "Maximum Players", text: "A maximum of " &
                 $mostExchanges & " players may be offered in a part exchange deal."))
    return
  var view = ExchangeView(side: side, buyer: swap.bid.club, seller: swap.sellerId,
                          namesWrongClub: wrongExchangeClub in office.kept)
  view.candidates = swap.listCandidates(side)
  if view.candidates.len > 0: swap.choose(view)
  else:
    display.tell(Message(team: view.leader, title: "Part Exchange",
                         text: swap.game.describeNobody(view)))
