## Let a player decide to which clubs he talks, and let these offer him a contract.

import std/options
import ../../ui/[languages, names]
import contract_offer, deal_day, exchange_contracts, trade

proc isTempted(day: DealDay; bid: Bid): bool =
  day.trade.wouldJoin(day.deal.player, bid.club, isLoan = bid.kind == onLoan)

proc canBeBought(day: DealDay): bool =
  ## Is there a club that he would join for good? Then nobody gets him on loan.
  for bid in day.deal.bids:
    if day.isTempted(bid) and bid.kind != onLoan: return true
  false

proc choose(day: var DealDay; canBeBought: bool): tuple[agreed, rejected: seq[string]] =
  ## Let him tell all clubs whether he talks to them. Returns their names.
  result = (agreed: @[], rejected: @[])
  for bid in day.deal.bids.mitems:
    let name = day.clubName(bid.club)
    if day.isTempted(bid) and not (bid.kind == onLoan and canBeBought): result.agreed.add name
    else:
      result.rejected.add name
      bid.state = dropped
  day.store

proc offerByPerson(day: DealDay; club: ClubId): Option[Contract] =
  ## Let the person who wants the player offer a contract.
  result = day.display.offerContract(day.trade, day.deal.player, club, boughtPlayer)
  if result.isSome:
    day.tell(club, tr("{player} Receives Offer", player = day.player.secondName),
             tr("{player} has received your offer of a contract.", player = day.player.fullName))
  else: day.announceStay(club)

proc offerContracts(day: var DealDay) =
  ## Let all clubs that he talks to offer a contract. One that does not is out.
  for bid in 0 ..< day.deal.bids.len:
    template own: untyped = day.deal.bids[bid]
    if own.state != active: continue
    let contract = if day.isHuman(own.club): day.offerByPerson(own.club)
                   else: some(day.trade.offerByComputer(day.deal.player, own.club))
    if contract.isSome:
      own.contract = contract
      day.store
      day.offerContracts(bid)
    else:
      own.state = dropped
      day.store

proc announceTalks(day: DealDay; agreed, rejected: seq[string]) =
  ## Say to which clubs he talks, and to which he does not.
  var news = tr("{player} has agreed to discuss terms with {clubs}.",
                player = day.player.fullName, clubs = agreed.joinNames)
  if rejected.len > 0:
    news.add " " & trCount(rejected.len, "He rejected the move to {clubs}.",
                           "He rejected the moves to {clubs}.", clubs = rejected.joinNames)
  day.tellListener(tr("{player} Agrees To Talk", player = day.player.secondName), news)

proc letPlayerDecide*(day: var DealDay): bool =
  ## A day on which the player thinks about where he could go. Returns whether the deal goes on.
  day.deal.passDay(playerDecides)
  day.store
  if day.deal.isDue(playerDecides):
    let canBeBought = day.canBeBought
    let (agreed, rejected) = day.choose(canBeBought)
    if agreed.len == 0: day.announceRejection(rejected)
    elif canBeBought:
      day.announceTalks(agreed, rejected)
      day.offerContracts
    day.deal.stage = playerSigns
  day.finish
