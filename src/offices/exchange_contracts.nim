## The contracts of players who are given in exchange for another one.

import std/options
import ../ui/[money, names]
import bidding, contract_offer, deal_day, transfer_office

template bid(day: DealDay; number: int): untyped = day.deal.bids[number]

proc tellNewPrice(day: DealDay; bid: int) =
  ## Say what is to be paid when somebody has dropped out.
  let buyer = day.bid(bid).club
  if not day.isHuman(buyer) and not day.isHuman(day.seller): return
  day.tell(if day.isHuman(buyer): buyer else: day.seller, "New Deal",
           "To complete the transfer deal, " & day.clubName(buyer) & " will now have to pay " &
             describeAmount(day.bid(bid).cash) & ".")

proc offerByPerson(day: DealDay; player: PlayerId): Option[Contract] =
  ## Let the person who sells offer a contract to somebody who comes in exchange.
  template person: untyped = day.game.players[player]
  result = day.display.offerContract(day.office, player, day.seller, exchangedPlayer)
  if result.isSome:
    day.tell(day.seller, person.secondName & " Receives Offer",
             person.fullName & " has received your offer of a contract.")
  else:
    day.tell(day.seller, person.secondName & " Removed From Deal",
             person.fullName & " has been removed from the part-exchange deal.")

proc offerContracts*(day: var DealDay; bid: int) =
  ## Let the club that sells offer a contract to each of them. Without one, he stays where he is.
  var isChanged = false
  var number = 0
  while number < day.bid(bid).exchanges.len:
    let player = day.bid(bid).exchanges[number].player
    let contract = if day.isHuman(day.seller): day.offerByPerson(player)
                   else: some(day.office.offerByComputer(player, day.seller))
    if contract.isSome:
      day.bid(bid).exchanges[number].contract = contract
      inc number
      day.store
    else:
      day.office.removeExchange(day.place(bid), number)
      day.readDeal
      isChanged = true
  if isChanged: day.tellNewPrice(bid)

proc announceAnswer(day: DealDay; player: PlayerId; buyer: ClubId; isAccepted: bool) =
  ## Say whether one of them signs.
  if not day.isHuman(buyer) and not day.isHuman(day.seller): return
  template person: untyped = day.game.players[player]
  let team = if day.isHuman(day.seller): day.seller else: buyer
  if isAccepted:
    day.tell(team, person.secondName & " Agrees", person.fullName &
             " has accepted the contract to play for " & day.clubName(day.seller) & ".")
  else:
    day.tell(team, person.secondName & " Rejects", person.fullName &
             " has rejected the contract to play for " & day.clubName(day.seller) &
             ". He is removed from the part-exchange deal.")

proc letExchangesSign*(day: var DealDay; bid: int) =
  ## Let each of them accept his contract, or drop out.
  var isChanged = false
  var number = 0
  while number < day.bid(bid).exchanges.len:
    let exchange = day.bid(bid).exchanges[number]
    let isAccepted = day.office.hasEnough(exchange.player, day.seller, exchange.contract.get)
    day.announceAnswer(exchange.player, day.bid(bid).club, isAccepted)
    if isAccepted: inc number
    else:
      day.office.removeExchange(day.place(bid), number)
      day.readDeal
      isChanged = true
  if isChanged: day.tellNewPrice(bid)
