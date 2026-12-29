## The contracts of players who are given in exchange for another one.

import std/options
import ../../ui/[languages, money, names]
import bidding, contract_offer, deal_day, trade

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

proc letExchangesSign*(day: var DealDay; bid: int) =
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
