## A player chooses a contract, and his transfer is carried out.

import std/options
import ../../sim/random
import ../../sim/clubs/finances
import ../../sim/players/morale
import ../../ui/[bids, display, languages, names, wording]
import bidding, contract_offer, trade

# --- Exchange contracts ---
# The contracts of players who are given in exchange for another one.

template bid(day: DealDay; number: int): untyped = day.deal.bids[number]

proc tellNewPrice(day: DealDay; bid: int) =
  ## Say what is to be paid when somebody has dropped out.
  let buyer = day.bid(bid).club
  if not day.isHuman(buyer) and not day.isHuman(day.seller): return
  day.tell(if day.isHuman(buyer): buyer else: day.seller, tr"New Deal",
           tr("To complete the transfer deal, {club} will now have to pay {amount}.",
              club = day.clubName(buyer), amount = describeAmount(day.bid(bid).cash)))

proc offerByPerson(day: DealDay; player: PlayerId): Option[Contract] =
  ## Let the person who sells offer a contract to somebody who comes in exchange.
  template person: untyped = day.game.players[player]
  result = day.display.offerContract(day.trade, player, day.seller, exchangedPlayer)
  if result.isSome:
    day.tell(day.seller, tr("{player} Receives Offer", player = person.secondName),
             tr("{player} has received your offer of a contract.", player = person.fullName))
  else:
    day.tell(day.seller, tr("{player} Removed From Deal", player = person.secondName),
             tr("{player} has been removed from the part-exchange deal.", player = person.fullName))

proc offerContracts*(day: var DealDay; bid: int) =
  ## Let the club that sells offer a contract to each of them. Without one, he stays where he is.
  var isChanged = false
  var number = 0
  while number < day.bid(bid).exchanges.len:
    let player = day.bid(bid).exchanges[number].player
    let contract = if day.isHuman(day.seller): day.offerByPerson(player)
                   else: some(day.trade.offerByComputer(player, day.seller))
    if contract.isSome:
      day.bid(bid).exchanges[number].contract = contract
      inc number
      day.store
    else:
      day.trade.removeExchange(day.place(bid), number)
      day.readDeal
      isChanged = true
  if isChanged: day.tellNewPrice(bid)

proc announceAnswer(day: DealDay; player: PlayerId; buyer: ClubId; isAccepted: bool) =
  ## Say whether one of them signs.
  if not day.isHuman(buyer) and not day.isHuman(day.seller): return
  template person: untyped = day.game.players[player]
  let team = if day.isHuman(day.seller): day.seller else: buyer
  if isAccepted:
    day.tell(team, tr("{player} Agrees", player = person.secondName),
             tr("{player} has accepted the contract to play for {club}.", player = person.fullName,
                club = day.clubName(day.seller)))
  else:
    day.tell(team, tr("{player} Rejects", player = person.secondName),
             tr("{player} has rejected the contract to play for {club}. He is removed from the " &
                "part-exchange deal.", player = person.fullName, club = day.clubName(day.seller)))

proc letExchangesSign(day: var DealDay; bid: int) =
  ## Let each of them accept his contract, or drop out.
  var isChanged = false
  var number = 0
  while number < day.bid(bid).exchanges.len:
    let exchange = day.bid(bid).exchanges[number]
    let isAccepted = day.trade.hasEnough(exchange.player, day.seller, exchange.contract.get)
    day.announceAnswer(exchange.player, day.bid(bid).club, isAccepted)
    if isAccepted: inc number
    else:
      day.trade.removeExchange(day.place(bid), number)
      day.readDeal
      isChanged = true
  if isChanged: day.tellNewPrice(bid)

# --- Completion ---
# Carry out the transfer that a player has decided for.

const
  leastTribunalShare = 50 ## percent of what the player is worth
  tribunalSpread = 50 ## The share is less than so many percent above the least.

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
  ## Say what is about to happen to all who are interested. False if somebody stops it. The fee is
  ## also set for the person of a country who does not want to hear of it, so nothing else changes.
  if day.game.findListener(day.deal).isNone: return true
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

# --- Signing ---
# Let a player choose among the contracts that he is offered.

type Choice = object
  ## What the player thinks so far.
  best: Option[int] ## the number of the bid that he likes most
  points: int ## how much he likes it
  rejected: seq[string] ## the clubs of the others

func wage(day: DealDay): float =
  ## What the player earns without the deal, or would by a new contract with his own club.
  if day.isReleased: 0.0
  elif day.player.offer.isSome: day.player.offer.get.wage
  else: day.player.wage

func explain(day: DealDay; bid: Bid; view: BoardView): string =
  ## Why a bid cannot be carried out, unless a board does not want to.
  let isYours = day.isHuman(bid.club)
  let yourLimit = tr("You have reached the maximum squad size of {number} players.",
                     number = fullSquad.spell)
  case view
  of sellerHasTooMany:
    if day.isHuman(day.seller) and not isYours: yourLimit
    else: tr("{club} have reached the maximum squad size of {number} players.",
             club = day.clubName(day.seller), number = fullSquad.spell)
  of buyerHasTooMany:
    if isYours: yourLimit
    else: tr("They have reached the maximum squad size of {number} players.",
             number = fullSquad.spell)
  of tooLittleMoney:
    if isYours: tr"You are unable to afford the cash required for the transfer."
    else: tr"They are unable to afford the cash required for the transfer."
  of isInjured:
    tr("{player} is currently suffering from {injury} and will be out for {time}.",
       player = day.player.fullName, injury = day.player.injury.trName,
       time = day.player.daysInjured.describeAbsence)
  of noWorkPermit: tr"The Department Of Employment have refused to issue a work permit."
  of agreed, sellerObjects, buyerObjects: ""

proc announceWithdrawal(day: DealDay; bid: Bid; view: BoardView) =
  let description = day.game.describeBid(day.deal.player, bid)
  let news = if day.isHuman(bid.club):
      tr("You have been forced to withdraw your {offer}.", offer = description)
    else: tr("{club} have withdrawn their {offer}.", club = day.clubName(bid.club),
             offer = description)
  let team = if day.isHuman(bid.club): bid.club else: day.listener.get
  day.tell(team, tr("{player} Approach Withdrawn", player = day.player.secondName),
           news & " " & day.explain(bid, view))

proc announceVeto(day: DealDay; bid: Bid; view: BoardView) =
  ## Tell the manager whose board does not let them do it.
  let (name, price) = (day.player.fullName, describePrice(bid.cash))
  if view == sellerObjects:
    day.tell(day.seller, tr"Board Veto",
             tr("The board have refused to sanction the transfer of {player} to {club} for " &
                "{price}.", player = name, club = day.clubName(bid.club), price = price))
  else:
    day.tell(bid.club, tr"Board Veto",
             tr("The board have refused to sanction the purchase of {player} from {club} for " &
                "{price}.", player = name, club = day.clubName(day.seller), price = price))

proc announce(day: DealDay; bid: Bid; view: BoardView) =
  ## Say why nothing comes of a bid, if a person is interested in it.
  if not day.isHuman(bid.club) and day.listener.isNone: return
  if view in {sellerObjects, buyerObjects}: day.announceVeto(bid, view)
  else: day.announceWithdrawal(bid, view)

proc judge(day: DealDay; bid: Bid): Option[int] =
  ## How much the player likes a bid, or none if he rejects it.
  let isLoan = bid.kind == onLoan
  if not isLoan and not day.trade.hasEnough(day.deal.player, bid.club, bid.contract.get):
    return none(int)
  # What a loan pays is not known. The original looks at a contract that was offered to somebody
  # else before and is still in its memory. A world has none, so there he earns what he does now.
  let gain = if bid.contract.isSome: weighWage(day.wage, bid.contract.get.wage) else: 0
  if not isLoan and not day.trade.wouldJoin(day.deal.player, bid.club, isLoan = false, gain):
    return none(int)
  some(gain + day.trade.findStanding(bid.club, withFunds = true) +
       day.game.liking(day.deal.player, bid.club) +
       day.trade.findHomesickness(day.deal.player, bid.club))

proc compare(day: DealDay; choice: var Choice; number: int) =
  ## Let the player think about one more bid. The first of equal ones stays the best.
  template name(bid: int): string = day.game.clubs[day.deal.bids[bid].club].englishShortName
  let points = day.judge(day.deal.bids[number])
  if points.isNone or choice.best.isSome and points.get <= choice.points:
    choice.rejected.add number.name
  else:
    if choice.best.isSome: choice.rejected.add choice.best.get.name
    choice.best = some(number)
    choice.points = points.get

proc chooseBid(day: var DealDay): Choice =
  var hasScolded = false
  result = Choice()
  for number in 0 ..< day.deal.bids.len:
    template own: untyped = day.deal.bids[number]
    day.letExchangesSign(number)
    let view = day.trade.askBoards(day.place(number), hasScolded)
    if view == agreed:
      day.compare(result, number)
      own.state = dropped
    else:
      day.announce(own, view)
      own.state = settled
    day.store

proc letPlayerSign*(day: var DealDay): bool =
  ## A day on which the player thinks about the contracts. Returns whether the deal goes on.
  day.deal.passDay(playerSigns)
  day.store
  if day.deal.isDue(playerSigns):
    let choice = day.chooseBid
    if choice.best.isSome: day.complete(choice.best.get, choice.rejected)
    elif choice.rejected.len > 0: day.announceRejection(choice.rejected)
  day.finish
