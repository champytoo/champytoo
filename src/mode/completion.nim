## Carry out the transfer that a player has decided for.

import std/[options, strutils]
import ../sim/[amounts, random]
import ../ui/[display, money, names, wording]
import deal_day, transfer_office

const
  leastTribunalShare = 50 ## percent of what the player is worth
  tribunalSpread = 50

template bid(day: DealDay; number: int): untyped = day.deal.bids[number]

proc setFee(day: var DealDay; number: int) =
  ## Let a tribunal say what a club has to pay that did not agree with the other one.
  var random = day.office.readRandom
  let share = float(leastTribunalShare + random.below(tribunalSpread))
  day.office.storeRandom(random)
  let worth = day.office.estimateWorth(day.deal.player, some(day.bid(number).club))
  day.bid(number).value = max(day.bid(number).value, roundDown(worth * share * 0.01))
  day.store

func describeFee(bid: Bid): string =
  if bid.value == 0: " Under the rules set down by the Bosman case, he moves on a free transfer."
  else: " The tribunal sets the fee at " & describeAmount(bid.value) & "."

func describeExchanges(day: DealDay; bid: Bid): string =
  ## Who comes for the player.
  var names: seq[string]
  for exchange in bid.exchanges: names.add day.game.players[exchange.player].fullName
  " " & names.joinNames & " will join " & day.clubName(day.seller) & " in part exchange."

func describeTransfer(day: DealDay; bid: Bid): string =
  ## Where the player goes, and what for.
  let way = case bid.kind
    of onLoan: " on loan"
    of withoutFee: " on a free transfer"
    of unlisted, listed, onRequest, contractEnding, asPlayerManager: ""
  result = day.player.fullName & " has agreed to join " & day.clubName(bid.club) & way & "."
  if bid.isForced: result.add bid.describeFee
  if bid.isForced and bid.value == 0 and day.office.cutsBosmanNews:
    result = bid.describeFee.strip
  if bid.exchanges.len > 0: result.add day.describeExchanges(bid)
  let isFeeKnown = bid.isForced and bid.cash == bid.value
  if bid.cash != 0 and not isFeeKnown:
    result.add " " & day.clubName(bid.club) & " must pay " & describeAmount(bid.cash) &
      " to complete the deal."

proc canStop(day: DealDay; bid: Bid): bool =
  ## Is there a person who can still say no? One who sells only while a contract binds the player.
  day.isHuman(bid.club) or day.isHuman(day.seller) and not day.player.isContractOver and
    not day.office.isFreeToJoin(day.deal.player, bid.club)

proc confirm(day: DealDay; bid: Bid; title, news: string): bool =
  ## Ask that person.
  let team = if day.isHuman(bid.club): bid.club else: day.seller
  let warning =
    if day.isHuman(bid.club) and day.player.daysInjured != 0:
      " >" & day.player.secondName & " is currently injured for " &
        day.player.daysInjured.describeAbsence & "."
    else: ""
  result = day.display.confirm(Message(team: team, title: title, player: some(day.deal.player),
    text: news & warning & " >Go ahead and complete the deal ?"))
  if not result: day.announceStay(team)

proc isSettled(day: var DealDay; number: int): bool =
  ## Say what is about to happen to all who are interested. False if somebody stops it.
  if day.listener.isNone: return true
  if day.bid(number).isForced: day.setFee(number)
  let bid = day.bid(number)
  let title = day.player.secondName & " Agrees To " & day.game.clubs[bid.club].englishShortName
  let news = day.describeTransfer(bid)
  if day.canStop(bid): return day.confirm(bid, title, news)
  day.tellListener(title, news)
  true

proc pay(day: DealDay; bid: Bid; seller: ClubId) =
  ## Count the money for both clubs.
  day.office.look
  template game: untyped = day.game
  var (selling, buying) = (game.clubs[seller], game.clubs[bid.club])
  selling.accounts[playerSales] += bid.cash
  buying.accounts[playerPurchases] += bid.cash
  day.office.storeClub(seller, selling)
  day.office.storeClub(bid.club, buying)

proc carryOut(day: DealDay; number: int; rejected: string) =
  ## Let the player go to his new club, and those who are exchanged for him to the old one.
  let bid = day.bid(number)
  let seller = day.seller
  if bid.kind == onLoan:
    day.office.beginLoan(day.deal.player, bid.club)
    return
  if day.player.isOnLoan: day.office.endLoan(day.deal.player)
  day.office.transfer(day.place(number), rejected)
  for exchange in 0 ..< bid.exchanges.len:
    day.office.transferExchange(day.place(number), exchange, seller)
  day.pay(bid, seller)

proc planAnew(day: DealDay; club: ClubId) =
  ## Let a club that has nobody else in sight look around again.
  if not day.isHuman(club) and
      day.game.countTalks(day.office.readDeals, club) == 1:
    day.office.renewShortlist(club)

proc complete*(day: var DealDay; number: int; rejected: seq[string]) =
  ## Let the player join the club of a bid, unless a person who has a say in it does not want to.
  if not day.isSettled(number): return
  let (seller, buyer) = (day.seller, day.bid(number).club)
  day.carryOut(number, rejected.joinNames)
  day.readAll
  day.planAnew(seller)
  day.planAnew(buyer)
