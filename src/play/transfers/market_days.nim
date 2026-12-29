## A day of the market: clubs and players decide about all deals, and new ones begin.

import std/[options, strutils]
import ../../sim/transfers/[bids, shopping]
import ../../ui/[display, languages, names]
import ../days/everybody
import bidding, contract_offer, signing, trade

# --- Club decision ---
# Let the club of a player decide about the bids for him.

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

proc letClubDecide(day: var DealDay): bool =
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

# --- Player decision ---
# Let a player decide to which clubs he talks, and let these offer him a contract.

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

proc letPlayerDecide(day: var DealDay): bool =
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

# --- Deal days ---
# Let all deals about players go on for a day.

proc goOn(day: var DealDay): bool =
  ## Let everybody who has thought long enough decide, which can take a deal through several stages
  ## at once. Returns whether it is still there afterwards.
  let steps = [clubDecides: letClubDecide, playerDecides: letPlayerDecide,
               playerSigns: letPlayerSign]
  for stage in DealStage:
    if day.deal.stage == stage:
      if not steps[stage](day): return false
      day.readDeal
  true

proc passDayOfDeals(display: Display; trade: Trade) =
  ## The part of each day that belongs to the deals.
  if trade.deals.len == 0: return
  trade.look
  var day = DealDay(display: display, trade: trade)
  while day.number < trade.deals.len:
    day.readDeal
    if day.game.hasToEndToday(day.deal) and not day.deal.isUrgent:
      day.deal.isUrgent = true
      day.store
    if day.game.isResting(day.deal) or day.goOn: inc day.number

# --- Market days ---
# The talks about players of a world, and the clubs that look for some.

proc letTalksGoOn*(people: People) =
  ## Let everybody who takes part in a deal go on with it for a day.
  people.display.passDayOfDeals(people.newTrade)

proc decide(people: People; trade: Trade; place: BidPlace; isForPerson: bool) =
  ## Let whoever has the player answer a bid that was just made.
  if isForPerson: people.display.decideAboutBid(trade, place, newBid)
  else: people.display.letClubAnswer(trade, place, newBid)

proc letClubsShop*(people: People) =
  ## Let the computer's clubs look for players.
  let trade = people.newTrade
  let outside = Outside(
    release: people.books.releaser,
    decide: proc (market: var Market; place: BidPlace; random: var Random) =
      let isForPerson = market.isForPerson(place)
      {.cast(noSideEffect).}: # the rules see only that the market has changed
        people.whileOthersAct: people.decide(trade, place, isForPerson))
  people.onNewMarket: people.market.shopAround(outside, people.random)
  people.showNews
