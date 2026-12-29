## Carry out the transfer that a player has decided for.

import std/options
import ../../sim/[amounts, random]
import ../../ui/[display, languages, money, names, wording]
import deal_day, trade

const
  leastTribunalShare = 50 ## percent of what the player is worth
  tribunalSpread = 50

template bid(day: DealDay; number: int): untyped = day.deal.bids[number]

proc setFee(day: var DealDay; number: int) =
  ## Let a tribunal say what a club has to pay that did not agree with the other one.
  let share = float(leastTribunalShare + day.trade.random.below(tribunalSpread))
  let worth = day.trade.estimateWorth(day.deal.player, some(day.bid(number).club))
  day.bid(number).value = max(day.bid(number).value, roundDown(worth * share * 0.01))
  day.store

func describeFee(bid: Bid): string =
  if bid.value == 0:
    tr"Under the rules set down by the Bosman case, he moves on a free transfer."
  else: tr("The tribunal sets the fee at {amount}.", amount = describeAmount(bid.value))

func describeExchanges(day: DealDay; bid: Bid): string =
  ## Who comes for the player.
  var names: seq[string]
  for exchange in bid.exchanges: names.add day.game.players[exchange.player].fullName
  trCount(names.len, "{players} will join {club} in part exchange.",
          "{players} will join {club} in part exchange.", players = names.joinNames,
          club = day.clubName(day.seller))

func describeTransfer(day: DealDay; bid: Bid): string =
  ## Where the player goes, and what for.
  let (name, club) = (day.player.fullName, day.clubName(bid.club))
  result = case bid.kind
    of onLoan: tr("{player} has agreed to join {club} on loan.", player = name, club = club)
    of withoutFee:
      tr("{player} has agreed to join {club} on a free transfer.", player = name, club = club)
    of unlisted, listed, onRequest, contractEnding, asPlayerManager:
      tr("{player} has agreed to join {club}.", player = name, club = club)
  if bid.isForced:
    if bid.value == 0 and cutBosmanNews in day.trade.kept: result = bid.describeFee
    else: result.add " " & bid.describeFee
  if bid.exchanges.len > 0: result.add " " & day.describeExchanges(bid)
  let isFeeKnown = bid.isForced and bid.cash == bid.value
  if bid.cash != 0 and not isFeeKnown:
    result.add " " & tr("{club} must pay {amount} to complete the deal.", club = club,
                        amount = describeAmount(bid.cash))

proc canStop(day: DealDay; bid: Bid): bool =
  ## Is there a person who can still say no? One who sells only while a contract binds the player.
  day.isHuman(bid.club) or day.isHuman(day.seller) and not day.player.isContractOver and
    not day.trade.isFreeToJoin(day.deal.player, bid.club)

proc confirm(day: DealDay; bid: Bid; title, news: string): bool =
  ## Ask that person.
  let team = if day.isHuman(bid.club): bid.club else: day.seller
  let warning =
    if day.isHuman(bid.club) and day.player.daysInjured != 0:
      " >" & tr("{player} is currently injured for {time}.", player = day.player.secondName,
                time = day.player.daysInjured.describeAbsence)
    else: ""
  result = day.display.confirm(Message(team: team, title: title, player: some(day.deal.player),
    text: news & warning & " >" & tr"Go ahead and complete the deal ?"))
  if not result: day.announceStay(team)

proc isSettled(day: var DealDay; number: int): bool =
  ## Say what is about to happen to all who are interested. False if somebody stops it.
  if day.listener.isNone: return true
  if day.bid(number).isForced: day.setFee(number)
  let bid = day.bid(number)
  let title = tr("{player} Agrees To {club}", player = day.player.secondName,
                 club = day.game.clubs[bid.club].englishShortName)
  let news = day.describeTransfer(bid)
  if day.canStop(bid): return day.confirm(bid, title, news)
  day.tellListener(title, news)
  true

proc pay(day: DealDay; bid: Bid; seller: ClubId) =
  ## Count the money for both clubs.
  day.game.clubs[seller].accounts[playerSales] += bid.cash
  day.game.clubs[bid.club].accounts[playerPurchases] += bid.cash

proc carryOut(day: DealDay; number: int; rejected: seq[string]) =
  ## Let the player go to his new club, and those who are exchanged for him to the old one.
  let bid = day.bid(number)
  let seller = day.seller
  if bid.kind == onLoan:
    day.trade.beginLoan(day.deal.player, bid.club)
    return
  if day.player.isOnLoan: day.trade.endLoan(day.deal.player)
  day.trade.transfer(day.place(number), rejected)
  for exchange in 0 ..< bid.exchanges.len:
    day.trade.transferExchange(day.place(number), exchange, seller)
  day.pay(bid, seller)

proc planAnew(day: DealDay; club: ClubId) =
  ## Let a club that has nobody else in sight look around again.
  if not day.isHuman(club) and
      day.game.countTalks(day.trade.deals, club) == 1:
    day.trade.renewShortlist(club)

proc complete*(day: var DealDay; number: int; rejected: seq[string]) =
  ## Let the player join the club of a bid, unless a person who has a say in it does not want to.
  if not day.isSettled(number): return
  let (seller, buyer) = (day.seller, day.bid(number).club)
  day.carryOut(number, rejected)
  day.readAll
  day.planAnew(seller)
  day.planAnew(buyer)
