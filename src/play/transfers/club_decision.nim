## Let the club of a player decide about the bids for him.

import std/[options, strutils]
import ../../ui/[languages, names]
import bid_answers, bid_decision, deal_day, trade

proc askClub(day: var DealDay; bid: int; moment: BidMoment) =
  ## Let whoever leads the club decide. A bid that is refused is over.
  if day.isHuman(day.seller) or day.game.isReservesOfHuman(day.seller):
    day.display.decideAboutBid(day.trade, day.place(bid), moment)
    day.readAll
  else:
    day.display.letClubAnswer(day.trade, day.place(bid), moment)
    day.readDeal
  if day.deal.bids[bid].answer == some(refused): day.deal.bids[bid].state = dropped
  day.store

proc keepUp(day: var DealDay; bid: int) =
  ## Let a club that the computer leads offer as much as another one.
  template own: untyped = day.deal.bids[bid]
  if day.isHuman(own.club) or own.answer == some(accepted) or own.value >= day.deal.highestBid:
    return
  let isRaised = day.trade.raiseBid(day.place(bid))
  day.readDeal
  if isRaised: day.askClub(bid, changedBid)
  else:
    own.state = dropped
    day.store

proc takeFromReserves(day: var DealDay; bid: int) =
  ## A club needs no talks about somebody in its own reserves.
  day.trade.move(day.deal.player, day.deal.bids[bid].club)
  day.deal.bids[bid].state = dropped

func listAccepted(day: DealDay): seq[string] =
  ## The clubs that may talk to the player.
  result = @[]
  for bid in day.deal.bids:
    if bid.answer == some(accepted): result.add day.game.clubs[bid.club].englishShortName

func joinChoices(names: seq[string]): string =
  ## Several names as `A, B or C`.
  if names.len < 2: names.join
  else: tr("{names} or {last}", names = names[0 .. ^2].join(", "), last = names[^1])

proc passOn(day: var DealDay) =
  ## Let the player decide as soon as his club has answered all bids, on the next day at the latest.
  let names = day.listAccepted
  for bid in day.deal.bids:
    if bid.answer == some(considered): return
  if names.len == 0: return
  day.deal.waits[clubDecides] = min(day.deal.waits[clubDecides], 1)
  if not day.deal.isDue(clubDecides): return
  day.tellListener(tr("{player} To Decide", player = day.player.secondName),
                   tr("{player} will decide whether he is interested in a move to {clubs}.",
                      player = day.player.fullName, clubs = names.joinChoices))
  day.deal.stage = playerDecides

proc letClubDecide*(day: var DealDay): bool =
  ## A day on which bids are waiting for an answer. Returns whether the deal goes on.
  day.deal.passDay(clubDecides)
  day.store
  for bid in 0 ..< day.deal.bids.len:
    template own: untyped = day.deal.bids[bid]
    if some(day.seller) == day.game.clubs[own.club].reserves:
      day.takeFromReserves(bid)
      return day.finish
    day.keepUp(bid)
    if own.state == active and own.answer == some(considered) and day.deal.isDue(clubDecides):
      day.askClub(bid, lastChance)
  day.passOn
  day.finish
